module Crwa
  class Client
    private def handle_iq(node : WANode)
      if ps = child(node, "pair-success")
        handle_pair_success(node, ps)
      elsif pd = child(node, "pair-device")
        reply_result(node)
        if @phone
          request_code
        else
          ref = String.new(bytes_of(pd, "ref"))
          keys = [@noise_pub, @identity_pub, @adv_secret].map { |k| Base64.strict_encode(k) }
          rotate_qr(pd, keys)
        end
      elsif node.attrs["xmlns"]? == "urn:xmpp:ping"
        reply_result(node)
      elsif node.attrs["id"]? == @code_iq && node.attrs["type"]? == "result"
        reg = child(node, "link_code_companion_reg") || raise "response without registration"
        @ref = bytes_of(reg, "link_code_pairing_ref")
        @on_code.try &.call("#{@code[0, 4]}-#{@code[4, 4]}")
      else
        Trace.debug "IQ attrs=#{node.attrs}"
        if c = node.content.as?(Array(WANode))
          c.each { |n| Trace.debug "  <#{n.tag}> #{n.attrs}" }
        end
      end
    end

    private def reply_result(node : WANode)
      attrs = {"to" => SERVER, "type" => "result"}
      node.attrs["id"]?.try { |id| attrs["id"] = id }
      send_node(WANode.new("iq", attrs))
    end

    private def handle_notification(node : WANode)
      send_ack(node)

      type = node.attrs["type"]?
      if reg = child(node, "link_code_companion_reg")
        finish_code(reg)
      elsif type == "encrypt"
        count = child(node, "count").try(&.attrs["value"]?.try(&.to_i?))
        upload_prekeys if count && count < 20
      elsif type == "w:gp2"
        @groups.delete(node.attrs["from"]); emit_group_event(node)
      else
        Trace.debug "NOTIFICATION #{node.attrs}"
      end
    end

    private def send_ack(node : WANode)
      attrs = {"class" => node.tag, "id" => node.attrs["id"], "to" => node.attrs["from"]}
      keys = ["participant", "recipient"]
      keys << "type" if node.tag != "message"
      keys.each { |k| node.attrs[k]?.try { |v| attrs[k] = v } }
      send_node(WANode.new("ack", attrs))
    end

    private def new_prekeys(count : Int32) : Array(WANode)
      path = "#{@session}.prekeys"
      privs = File.exists?(path) ? Hash(String, String).from_json(File.read(path)) : {} of String => String
      first = Math.max(@next_prekey, (privs.keys.max_of?(&.to_u32) || 0_u32) + 1)
      keys = Array.new(count) do |i|
        id = first + i.to_u32
        priv, pub = keypair
        privs[id.to_s] = Base64.strict_encode(priv)
        WANode.new("key", content: [
          WANode.new("id", content: id3(id.to_i)),
          WANode.new("value", content: pub),
        ])
      end
      @next_prekey = first + count.to_u32
      Disk.write(path, privs.to_json)
      keys
    end

    private def signed_prekey : WANode
      WANode.new("skey", content: [
        WANode.new("id", content: id3(1)),
        WANode.new("value", content: @skey_pub),
        WANode.new("signature", content: XEdDSA.sign(@identity_priv, Bytes[5_u8] + @skey_pub)),
      ])
    end

    private def upload_prekeys(count : Int32 = 50)
      attrs = {"to" => SERVER, "type" => "set", "xmlns" => "encrypt", "id" => Random::Secure.hex(8)}
      send_node(WANode.new("iq", attrs, [
        WANode.new("registration", content: @regid),
        WANode.new("type", content: Bytes[5_u8]),
        WANode.new("identity", content: @identity_pub),
        WANode.new("list", content: new_prekeys(count)),
        signed_prekey,
      ]))
      @uploaded = true
      save
    end

    private def device_identity : Bytes
      path = "#{@session}.account"
      raise "missing #{path}: pair again" unless File.exists?(path)
      Base64.decode(File.read(path))
    end

    private def handle_receipt(node : WANode)
      send_ack(node)
      if node.attrs["type"]? == "retry"
        dispatch("retry") { handle_retry(node) }
      else
        emit_receipt(node)
      end
      @on_node.try &.call(node)
    end
  end
end
