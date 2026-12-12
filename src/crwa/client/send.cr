require "../wabinary/stanza"
module Crwa
  record Sent, chat : String, message : Bytes, type : String, mediatype : String?

  class Client
    SENT_LIMIT = 500

    @pending = {} of String => Channel(WANode)
    @sent = {} of String => Sent

    def send_text(to : String, text : String) : String
      message = ArmBuilder.new
      message.string_field(1, text)
      send_message(to, message.to_slice)
    end

    def reply(msg : Message, text : String) : String
      send_text(msg.chat, text)
    end

    def send_message(to : String, message : Bytes, type : String = "text", mediatype : String? = nil, extra : Hash(String, String) = {} of String => String, nodes : Array(WANode) = [] of WANode,
                     recipients : Array(String)? = nil) : String
      chat = to.includes?('@') ? to : "#{to.gsub(/\D/, "")}#{SERVER}"
      id = "3EB0" + Random::Secure.hex(9).upcase
      @sent[id] = Sent.new(chat, message, type, mediatype)
      @sent.shift if @sent.size > SENT_LIMIT

      target = chat.ends_with?("@s.whatsapp.net") ? recipient(chat) : chat
      attrs = {"to" => target, "type" => type, "id" => id}.merge(extra)
      if chat.ends_with?("@newsletter")
        plain_attrs = {} of String => String
        mediatype.try { |m| plain_attrs["mediatype"] = m }
        content = [WANode.new("plaintext", plain_attrs, message)]
        prekey = false
        pending = [] of String
      elsif chat.ends_with?("@g.us") || chat.ends_with?("@broadcast")
        members = chat.ends_with?("@broadcast") ? (recipients || raise ArgumentError.new("a broadcast needs recipients")) : nil
        content, prekey, pending = group_content(chat, message, mediatype, members)
      else
        devices = devices_for(target)
        enc_nodes, prekey = encrypt_for(devices, message, mediatype, chat)
        content = [WANode.new("participants", content: enc_nodes)]
        pending = [] of String
      end
      send_node(Crwa.message_stanza(attrs, content, prekey ? device_identity : nil, nodes))
      sender_keys.mark_shared(chat, pending) unless pending.empty?
      id
    end

    private def request(xmlns : String, content : Array(WANode), type : String = "get", to : String = SERVER) : WANode
      id = Random::Secure.hex(8)
      channel = Channel(WANode).new(1)
      @pending[id] = channel
      send_node(WANode.new("iq", {"to" => to, "type" => type, "xmlns" => xmlns, "id" => id}, content))
      select
      when response = channel.receive
        raise "query error #{xmlns}" if response.attrs["type"]? == "error"
        response
      when timeout(20.seconds)
        @pending.delete(id)
        raise "no response from server (#{xmlns})"
      end
    end

    private def children(node : WANode?) : Array(WANode)
      node.try(&.content.as?(Array(WANode))) || [] of WANode
    end

    private def device_of(jid : String) : Int32
      jid.match(/:(\d+)@/).try(&.[1].to_i) || 0
    end

    private def devices_for(chat : String) : Array(String)
      own = chat.ends_with?("@lid") ? @lid : @jid
      users = [chat, "#{user_of(own)}@#{chat.split('@')[1]}"].uniq
      ready_devices(fetch_devices(users))
    end

    private def ready_devices(devices : Array(String)) : Array(String)
      devices = devices.reject { |d| mine?(d) && device_of(d) == device_of(@jid) }
      create_sessions(devices.reject { |d| store.session?(d) })
      devices.select { |d| store.session?(d) }
    end

    private def enc_node(type : String, data : Bytes, mediatype : String?) : WANode
      attrs = {"v" => "2", "type" => type}
      mediatype.try { |m| attrs["mediatype"] = m }
      WANode.new("enc", attrs, data)
    end

    private def envelope(device : String, chat : String?, message : Bytes) : Bytes
      return message unless chat && mine?(device)
      sent = ArmBuilder.new
      sent.string_field(1, chat)
      sent.message_field(2, message)
      copy = ArmBuilder.new
      copy.message_field(31, sent.to_slice)
      copy.to_slice
    end

    private def encrypt_for(devices : Array(String), message : Bytes, mediatype : String?,
                            chat : String? = nil) : {Array(WANode), Bool}
      prekey = false
      nodes = devices.map do |device|
        type, data = store.encrypt(device, envelope(device, chat, message), @regid)
        prekey ||= type == "pkmsg"
        WANode.new("to", {"jid" => device}, [enc_node(type, data, mediatype)])
      end
      {nodes, prekey}
    end

    private def fetch_devices(users : Array(String)) : Array(String)
      list = users.map { |jid| WANode.new("user", {"jid" => jid}) }
      query = WANode.new("usync",
        {"sid" => Random::Secure.hex(8), "mode" => "query", "last" => "true", "index" => "0", "context" => "message"},
        [WANode.new("query", content: [WANode.new("devices", {"version" => "2"})]),
         WANode.new("list", content: list)])

      response = request("usync", [query])
      usync = child(response, "usync") || raise "invalid usync response"
      children(child(usync, "list")).flat_map do |user|
        name, server = user.attrs["jid"].split('@'); name = name.split(':')[0]
        devices = child(user, "devices").try { |d| child(d, "device-list") }
        children(devices).map do |d|
          id = d.attrs["id"]
          id == "0" ? "#{name}@#{server}" : "#{name}:#{id}@#{server}"
        end
      end
    end

    private def create_sessions(devices : Array(String))
      return if devices.empty?
      users = devices.map { |jid| WANode.new("user", {"jid" => jid}) }
      response = request("encrypt", [WANode.new("key", content: users)])
      children(child(response, "list")).each { |user| create_session(user.attrs["jid"], user) }
    end

    private def create_session(jid : String, user : WANode)
      skey = child(user, "skey") || return
      identity = bytes_of(user, "identity")
      signed = bytes_of(skey, "value")
      valid = XEdDSA.verify(identity, Bytes[5_u8] + signed, bytes_of(skey, "signature"))
      unless valid
        Trace.warn "invalid prekey signature for #{jid}, continuing anyway"
      end

      one_time = child(user, "key")
      store.create(jid, identity, signed, number(bytes_of(skey, "id")),
        one_time.try { |k| bytes_of(k, "value") },
        one_time.try { |k| number(bytes_of(k, "id")) })
    end

    private def number(bytes : Bytes) : UInt32
      bytes.reduce(0_u32) { |n, b| (n << 8) | b }
    end
  end
end
