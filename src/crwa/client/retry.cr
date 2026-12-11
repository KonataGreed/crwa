module Crwa
  class Client
    MAX_RETRIES = 5

    @retries = Hash(String, Int32).new(0)

    # We could not decrypt: ask the sender to resend with fresh keys
    private def send_retry(node : WANode)
      id = node.attrs["id"]
      count = (@retries[id] += 1)
      return if count > MAX_RETRIES

      attrs = {"id" => id, "type" => "retry", "to" => node.attrs["from"]}
      node.attrs["participant"]?.try { |p| attrs["participant"] = p }
      send_node(WANode.new("receipt", attrs, [
        WANode.new("retry", {"count" => count.to_s, "id" => id, "t" => node.attrs["t"]? || "0", "v" => "1"}),
        WANode.new("registration", content: @regid),
        WANode.new("keys", content: [
          WANode.new("type", content: Bytes[5_u8]),
          WANode.new("identity", content: @identity_pub),
          new_prekeys(1).first,
          signed_prekey,
          WANode.new("device-identity", content: device_identity),
        ]),
      ]))
    end

    # Someone could not decrypt what we sent: resend to that device only
    private def handle_retry(node : WANode)
      info = child(node, "retry") || return
      id = info.attrs["id"]
      sent = @sent[id]? || return
      return if info.attrs.fetch("count", "1").to_i > MAX_RETRIES

      device = node.attrs["participant"]? || node.attrs["from"]
      keys = child(node, "keys")
      keys ? create_session(device, keys) : create_sessions([device])
      return unless store.session?(device)

      group = sent.chat.ends_with?("@g.us")
      type, data = store.encrypt(device, envelope(device, group ? nil : sent.chat, sent.message), @regid)
      attrs = {"id" => id, "type" => sent.type, "to" => group ? sent.chat : device}
      attrs["participant"] = device if group
      content = [enc_node(type, data, sent.mediatype)]
      content << WANode.new("device-identity", content: device_identity) if type == "pkmsg"
      send_node(WANode.new("message", attrs, content))
      sender_keys.unshare(sent.chat, device) if group
    end
  end
end
