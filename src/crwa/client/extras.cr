module Crwa
  class Client
    # Device shown to the phone when pairing (1 = Chrome, 16 = Android phone)
    property browser_id : Int32 = 1
    property browser_name : String = "Chrome (Linux)"

    # Builds a WhatsApp MessageKey (protobuf)
    private def message_key(chat : String, id : String, from_me : Bool, participant : String? = nil) : Bytes
      k = ArmBuilder.new
      k.string_field(1, chat)
      k.bool_field(2, from_me)
      k.string_field(3, id)
      participant.try { |p| k.string_field(4, p) }
      k.to_slice
    end

    # ProtocolMessage (field 12) wraps edits and revokes
    private def send_protocol(chat : String, proto : ArmBuilder, edit_attr : String) : String
      msg = ArmBuilder.new
      msg.message_field(12, proto.to_slice)
      send_message(chat, msg.to_slice, "text", nil, {"edit" => edit_attr})
    end

    # Edit one of your own text messages
    def edit_message(chat : String, id : String, text : String) : String
      inner = ArmBuilder.new
      inner.string_field(1, text)
      p = ArmBuilder.new
      p.message_field(1, message_key(chat, id, true))
      p.varint_field(2, 14) # type MESSAGE_EDIT
      p.message_field(14, inner.to_slice)
      p.varint_field(15, Time.utc.to_unix_ms)
      send_protocol(chat, p, "1")
    end

    # Delete for everyone. Pass participant to delete someone else's message as admin
    def delete_message(chat : String, id : String, participant : String? = nil) : String
      p = ArmBuilder.new
      p.message_field(1, message_key(chat, id, participant.nil?, participant))
      send_protocol(chat, p, participant ? "8" : "7")
    end

    # Empty emoji removes the reaction
    def react(chat : String, id : String, emoji : String, from_me : Bool = false, participant : String? = nil) : String
      r = ArmBuilder.new
      r.message_field(1, message_key(chat, id, from_me, participant))
      r.string_field(2, emoji)
      r.varint_field(4, Time.utc.to_unix_ms)
      msg = ArmBuilder.new
      msg.message_field(46, r.to_slice)
      send_message(chat, msg.to_slice, "reaction")
    end

    # Only admins can send messages
    def set_announce(jid : String, on : Bool)
      request(GROUPS, [WANode.new(on ? "announcement" : "not_announcement")], "set", jid)
    end

    # Only admins can edit group info
    def set_locked(jid : String, on : Bool)
      request(GROUPS, [WANode.new(on ? "locked" : "unlocked")], "set", jid)
    end

    def set_description(jid : String, text : String)
      body = WANode.new("body", content: text)
      request(GROUPS, [WANode.new("description", {"id" => Random::Secure.hex(4).upcase}, [body])], "set", jid)
    end

    # Returns https://chat.whatsapp.com/<code>
    def invite_link(jid : String) : String
      response = request(GROUPS, [WANode.new("invite")], "get", jid)
      code = child(response, "invite").try(&.attrs["code"]?) || raise "no invite code"
      "https://chat.whatsapp.com/#{code}"
    end

    # Accepts a full link or just the code
    def join_group(link : String) : String
      code = link.split('/').last
      response = request(GROUPS, [WANode.new("invite", {"code" => code})], "set", "g.us")
      child(response, "group").try(&.attrs["jid"]?) || ""
    end
  end
end

module Crwa
  # Device identity shown on the phone's "Linked devices" screen
  record Browser, os : String, name : String, platform : Int32, version : String = ""

  module Browsers
    CHROME         = Browser.new("Linux", "Chrome", 1)
    FIREFOX        = Browser.new("Linux", "Firefox", 2)
    ANDROID_CHROME = Browser.new("Android", "Chrome", 1, "13") # experimental
    ANDROID_PHONE  = Browser.new("Android", "Android", 16, "13") # experimental
  end

  class Client
    @on_disconnect : (String ->)?

    # Call before connect. Sets what the phone shows when pairing
    def browser=(b : Browser)
      @browser_id = b.platform
      @browser_name = "#{b.name} (#{b.os})"
      ClientPayload.os_name = b.os
      ClientPayload.platform_type = b.platform
    end

    # Fires on every socket close; the client reconnects by itself
    def on_disconnect(&block : String ->)
      @on_disconnect = block
    end

    # Reads the bool flag of a media message: ptt (audio), gifPlayback (video), isAnimated (sticker)
    private def media_flag(kind : Symbol, raw : Bytes) : Bool
      field = case kind
              when :audio   then 6
              when :video   then 8
              when :sticker then 13
              else               return false
              end
      Arm.fields(raw)[field]? == 1_u64
    end
  end
end
