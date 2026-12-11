module Crwa
  class Client
    # Location pin
    def send_location(to : String, lat : Float64, lng : Float64, name : String? = nil, address : String? = nil) : String
      loc = ArmBuilder.new
      name.try { |n| loc.string_field(3, n) }
      address.try { |a| loc.string_field(4, a) }
      body = Arm.double_field(1, lat) + Arm.double_field(2, lng) + loc.to_slice
      msg = ArmBuilder.new
      msg.message_field(5, body)
      send_message(to, msg.to_slice)
    end

    # Contact card (vCard)
    def send_contact(to : String, name : String, phone : String) : String
      digits = phone.gsub(/\D/, "")
      vcard = "BEGIN:VCARD\nVERSION:3.0\nFN:#{name}\nTEL;type=CELL;waid=#{digits}:+#{digits}\nEND:VCARD"
      c = ArmBuilder.new
      c.string_field(1, name)
      c.string_field(16, vcard)
      msg = ArmBuilder.new
      msg.message_field(4, c.to_slice)
      send_message(to, msg.to_slice)
    end

    # Text that tags people. mentions: JIDs, and the text should contain @number for each
    def send_mentions(to : String, text : String, mentions : Array(String)) : String
      ctx = ArmBuilder.new
      mentions.each { |j| ctx.string_field(15, j.includes?('@') ? j : "#{j.gsub(/\D/, "")}#{SERVER}") }
      ext = ArmBuilder.new
      ext.string_field(1, text)
      ext.message_field(17, ctx.to_slice)
      msg = ArmBuilder.new
      msg.message_field(6, ext.to_slice)
      send_message(to, msg.to_slice)
    end

    # Disappearing messages: 0 (off), 86400 (24h), 604800 (7d), 7776000 (90d)
    def set_ephemeral(chat : String, seconds : Int32) : String
      p = ArmBuilder.new
      p.varint_field(2, 3) # EPHEMERAL_SETTING
      p.varint_field(4, seconds)
      msg = ArmBuilder.new
      msg.message_field(12, p.to_slice)
      send_message(chat, msg.to_slice)
    end

    def block(jid : String)
      request("blocklist", [WANode.new("item", {"action" => "block", "jid" => jid})], "set")
    end

    def unblock(jid : String)
      request("blocklist", [WANode.new("item", {"action" => "unblock", "jid" => jid})], "set")
    end

    # Profile "About" text
    def set_about(text : String)
      request("status", [WANode.new("status", content: text)], "set")
    end

    # Which of these phone numbers have WhatsApp? Returns their JIDs
    def on_whatsapp(numbers : Array(String)) : Array(String)
      list = numbers.map { |n| WANode.new("user", content: [WANode.new("contact", content: "+#{n.gsub(/\D/, "")}")]) }
      query = WANode.new("usync",
        {"sid" => Random::Secure.hex(8), "mode" => "query", "last" => "true", "index" => "0", "context" => "interactive"},
        [WANode.new("query", content: [WANode.new("contact")]), WANode.new("list", content: list)])
      response = request("usync", [query])
      usync = child(response, "usync") || raise "invalid usync response"
      children(child(usync, "list")).select do |u|
        child(u, "contact").try(&.attrs["type"]?) == "in"
      end.map { |u| u.attrs["jid"] }
    end

    def on_whatsapp?(number : String) : Bool
      !on_whatsapp([number]).empty?
    end

    # Group name and size from an invite link, without joining
    def group_from_link(link : String) : Group
      code = link.split('/').last
      response = request(GROUPS, [WANode.new("invite", {"code" => code})], "get", "g.us")
      parse_group(child(response, "group") || raise "invalid invite")
    end
  end
end
