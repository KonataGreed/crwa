require "../lidmap"

module Crwa
  class Client
    @lid_map : LidMap?

    private def lid_map : LidMap
      @lid_map ||= LidMap.load("#{@session}.lids")
    end

    private def remember_lid(lid : String, phone : String)
      return unless cr.lid?(lid) && cr.user?(phone)
      lid = cr.bare(lid)
      phone = cr.bare(phone)
      return unless lid_map.learn(lid, phone)
      Disk.write("#{@session}.lids", lid_map.pairs.to_json)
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

    # Address to use when sending: the LID if we already know it, otherwise the chat itself.
    # Cache-only on purpose, so sending never waits on a network lookup.
    def recipient(chat : String) : String
      return chat unless cr.user?(chat)
      if lid = lid_map[cr.bare(chat)]?
        return lid if cr.lid?(lid)
      end
      chat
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
      lid_map.lids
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
