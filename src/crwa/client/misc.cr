module Crwa
  module Usync
    def self.abouts(response : WANode) : Hash(String, String)
      found = {} of String => String
      usync = kids(response).find { |n| n.tag == "usync" } || return found
      list = kids(usync).find { |n| n.tag == "list" } || return found
      kids(list).each do |user|
        jid = user.attrs["jid"]? || next
        status = kids(user).find { |n| n.tag == "status" } || next
        text = case content = status.content
               when String then content
               when Bytes  then String.new(content)
               else             ""
               end
        found[jid] = text
      end
      found
    end

    private def self.kids(node : WANode) : Array(WANode)
      node.content.as?(Array(WANode)) || [] of WANode
    end
  end

  class Client
    @booted = Time.utc

    def ping_server : Time::Span
      started = Time.utc
      request("w:p", [WANode.new("ping")], "get")
      Time.utc - started
    end

    def uptime : Time::Span
      Time.utc - @booted
    end

    def blocked?(jid : String) : Bool
      blocklist.any? { |blocked| CR.same_user?(blocked, jid) }
    end

    def about(jid : String) : String?
      abouts([jid]).values.first?
    end

    def abouts(jids : Array(String)) : Hash(String, String)
      list = CR.jids(jids).map { |jid| WANode.new("user", {"jid" => CR.bare(jid)}) }
      query = WANode.new("usync",
        {"sid" => Random::Secure.hex(8), "mode" => "query", "last" => "true", "index" => "0", "context" => "interactive"},
        [WANode.new("query", content: [WANode.new("status")]), WANode.new("list", content: list)])
      Usync.abouts(request("usync", [query]))
    end

    def devices_of(jid : String) : Array(String)
      fetch_devices([CR.bare(CR.jid(jid))])
    end

    def presence_of(jid : String) : Presence?
      @presences[CR.bare(CR.jid(jid))]?
    end

    def online?(jid : String) : Bool?
      presence_of(jid).try(&.online)
    end

    def last_seen(jid : String) : Time?
      presence_of(jid).try(&.last_seen)
    end

    def privacy(name : String) : String?
      privacy_settings[name]?
    end

    def set_last_seen(value : String)
      set_privacy("last", value)
    end

    def set_online_privacy(value : String)
      set_privacy("online", value)
    end

    def set_profile_photo_privacy(value : String)
      set_privacy("profile", value)
    end

    def set_about_privacy(value : String)
      set_privacy("status", value)
    end

    def set_read_receipts(on : Bool)
      set_privacy("readreceipts", on ? "all" : "none")
    end

    def set_who_can_add_to_groups(value : String)
      set_privacy("groupadd", value)
    end

    def set_who_can_call(value : String)
      set_privacy("calladd", value)
    end

    def set_who_can_message(value : String)
      set_privacy("messages", value)
    end
  end
end
