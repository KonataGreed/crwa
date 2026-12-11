module Crwa
  class Client
    @lid_map : Hash(String, String)?

    private def lid_map : Hash(String, String)
      @lid_map ||= begin
        path = "#{@session}.lids"
        File.exists?(path) ? Hash(String, String).from_json(File.read(path)) : {} of String => String
      rescue
        {} of String => String
      end
    end

    private def remember_lid(lid : String, phone : String)
      return unless lid.ends_with?("@lid") && phone.ends_with?("@s.whatsapp.net")
      lid = cr.bare(lid)
      phone = cr.bare(phone)
      return if lid_map[lid]? == phone
      lid_map[lid] = phone
      lid_map[phone] = lid
      Disk.write("#{@session}.lids", lid_map.to_json)
    end

    private def learn_lids(node : WANode)
      from = node.attrs["from"]? || return
      if pn = node.attrs["sender_pn"]?
        remember_lid(from, pn)
      end
      if participant = node.attrs["participant"]?
        node.attrs["participant_pn"]?.try { |pn| remember_lid(participant, pn) }
        node.attrs["participant_lid"]?.try { |lid| remember_lid(lid, participant) }
      end
      node.attrs["sender_lid"]?.try { |lid| remember_lid(lid, from) }
    end

    def lid_for(phone : String) : String?
      jid = cr.bare(cr.jid(phone))
      return jid if cr.lid?(jid)
      lid_map[jid]? || fetch_lids([jid])[jid]?
    end

    def phone_for(lid : String) : String?
      jid = cr.bare(lid)
      return jid unless cr.lid?(jid)
      lid_map[jid]?
    end

    def lids : Hash(String, String)
      lid_map.select { |key, _| cr.lid?(key) }
    end

    def fetch_lids(phones : Array(String)) : Hash(String, String)
      list = phones.map { |p| WANode.new("user", {"jid" => cr.bare(cr.jid(p))}) }
      query = WANode.new("usync",
        {"sid" => Random::Secure.hex(8), "mode" => "query", "last" => "true", "index" => "0", "context" => "interactive"},
        [WANode.new("query", content: [WANode.new("lid")]), WANode.new("list", content: list)])
      response = request("usync", [query])
      usync = child(response, "usync") || raise "invalid usync response"
      found = {} of String => String
      children(child(usync, "list")).each do |user|
        lid = child(user, "lid").try(&.attrs["val"]?) || next
        found[user.attrs["jid"]] = lid
        remember_lid(lid, user.attrs["jid"])
      end
      found
    end
  end
end
