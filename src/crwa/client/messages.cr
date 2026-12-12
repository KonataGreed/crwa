module Crwa
  class Client
    private def store : SignalStore
      @store ||= begin
        path = "#{@session}.prekeys"
        path = "crwa/prekeys.json" unless File.exists?(path)
        SignalStore.new("#{@session}.signal", path, @identity_priv, @identity_pub, @skey_priv)
      end
    end

    private def sender_keys : SenderKeyStore
      @sender_keys ||= SenderKeyStore.new("#{@session}.senderkeys")
    end

    private def handle_message(node : WANode)
      learn_lids(node)
      learn_name(node)
      from = node.attrs["from"]
      encs = children(node).select { |n| n.tag == "enc" }
      return send_ack(node) if encs.empty? || (from.ends_with?("@broadcast") && !(@statuses && from == STATUS))

      sender = node.attrs["participant"]? || from
      plains = [] of Bytes
      duplicate = false
      encs.sort_by { |e| e.attrs["type"] == "skmsg" ? 1 : 0 }.each do |enc|
        plains << decrypt_enc(from, sender, enc)
      rescue DuplicateMessage
        duplicate = true
      rescue ex
        Trace.warn "could not decrypt #{node.attrs["id"]}: #{ex.message}"
      end

      if plains.empty? && !duplicate
        send_retry(node)
        return
      end
      @retries.delete(node.attrs["id"])
      send_node(WANode.new("receipt", receipt_attrs(node, from, sender)))
      plains.each { |plain| emit_message(node, plain) }
    end

    private def decrypt_enc(from : String, sender : String, enc : WANode) : Bytes
      data = enc.content.as?(Bytes) || raise "empty enc"
      type = enc.attrs["type"]
      return sender_keys.decrypt(from, sender, data) if type == "skmsg"

      plain = store.decrypt(sender, type, data)
      learn_sender_key(sender, plain)
      plain
    end

    private def learn_sender_key(sender : String, plain : Bytes)
      skdm = unwrap(plain)[2]? || return
      fields = Arm.decode(skdm)
      group = string(fields, 1) || return
      sender_keys.add(group, sender, fields[2]? || return)
    end

    private def receipt_attrs(node : WANode, from : String, sender : String) : Hash(String, String)
      attrs = {"to" => from, "id" => node.attrs["id"]}
      attrs["participant"] = sender if from.ends_with?("@g.us") || from == STATUS
      if node.attrs["category"]? == "peer"
        attrs["type"] = "peer_msg"
      elsif mine?(sender)
        attrs["type"] = "sender"
        node.attrs["recipient"]?.try { |r| attrs["recipient"] = r }
      end
      attrs
    end

    private def unwrap(data : Bytes) : Hash(Int32, Bytes)
      msg = Arm.decode(data)
      if sent = msg[31]?
        return unwrap(Arm.decode(sent)[2])
      end
      {37, 40, 53, 55, 134}.each do |field|
        if wrapper = msg[field]?
          return unwrap(Arm.decode(wrapper)[1])
        end
      end
      msg
    end

    private def string(fields : Hash(Int32, Bytes), n : Int32) : String?
      fields[n]?.try { |b| String.new(b) }
    end

    private def parse_media(msg : Hash(Int32, Bytes)) : {Media?, String?}
      LAYOUT.each do |kind, l|
        next unless raw = msg[l.msg]?
        f = Arm.decode(raw)
        media = Media.new(kind, string(f, l.mime) || "", f[l.key], String.new(f[l.path]),
          l.name.try { |n| string(f, n) }, string(f, 1) || "", media_flag(kind, raw))
        return {media, l.caption.try { |n| string(f, n) }}
      end
      {nil, nil}
    end

    private def emit_message(node : WANode, plain : Bytes)
      msg = unwrap(plain)
      return if history_notice(msg)
      return if emit_event(node, msg)
      media, caption = parse_media(msg)
      picked = Interactive.reply(msg)
      text = string(msg, 1) || msg[6]?.try { |x| string(Arm.decode(x), 1) } || caption || picked.try(&.[1])
      extras = Content.read(plain, msg)
      return unless text || media || extras.any?
      remember_incoming_poll(node.attrs["id"], node.attrs["participant"]? || node.attrs["from"], msg, extras.poll)

      from = node.attrs["from"]
      sender = node.attrs["participant"]? || from
      from_me = mine?(sender)
      chat = from.ends_with?("@g.us") ? from : (from_me ? node.attrs["recipient"]? : nil) || from
      chat = chat.sub(/:\d+@/, "@")
      time = Time.unix(node.attrs["t"].to_i64)
      message = Message.new(node.attrs["id"], chat, sender, from_me,
        from_me && mine?(chat), text || "", media, time, picked.try(&.[0]), find_quote(msg),
        extras.kind, extras.location, extras.contacts, extras.poll, extras.view_once)
      remember_message(message)
      return if deliver_to_waiter(message)
      spawn do
        @on_message.try &.call(message)
      rescue ex
        Trace.error "error in on_message: #{ex.message}"
        @on_error.try &.call(ex)
      end
    end
  end
end
