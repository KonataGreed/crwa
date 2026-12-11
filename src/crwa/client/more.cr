module Crwa
  record GroupEvent, group : String, action : String, participants : Array(String), actor : String, detail : String

  class Client
    @on_group_event : (GroupEvent ->)?

    def on_group_event(&block : GroupEvent ->)
      @on_group_event = block
    end

    private def emit_group_event(node : WANode)
      actor = node.attrs["participant"]? || ""
      children(node).each do |n|
        people = children(n).select { |c| c.tag == "participant" }.map { |c| c.attrs["jid"] }
        dispatch("on_group_event") { @on_group_event.try &.call(GroupEvent.new(node.attrs["from"], n.tag, people, actor, n.attrs["subject"]? || "")) }
      end
    end

    def me : String
      @jid
    end

    def connected? : Bool
      !@ns.nil? && !@stopped
    end

    def react(msg : Message, emoji : String) : String
      who = msg.group? && !msg.from_me? ? msg.sender.sub(/:\d+@/, "@") : nil
      react(msg.chat, msg.id, emoji, msg.from_me?, who)
    end

    private def request_ex(extra : Hash(String, String), xmlns : String, content : Array(WANode),
                           type : String = "get", to : String = SERVER) : WANode
      id = Random::Secure.hex(8)
      channel = Channel(WANode).new(1)
      @pending[id] = channel
      attrs = {"to" => to, "type" => type, "xmlns" => xmlns, "id" => id}.merge(extra)
      send_node(WANode.new("iq", attrs, content))
      select
      when response = channel.receive
        raise "query error #{xmlns}" if response.attrs["type"]? == "error"
        response
      when timeout(20.seconds)
        @pending.delete(id)
        raise "no response (#{xmlns})"
      end
    end

    def profile_picture(jid : String, full : Bool = false) : String?
      extra = mine?(jid) ? {} of String => String : {"target" => jid}
      pic = WANode.new("picture", {"type" => full ? "image" : "preview", "query" => "url"})
      child(request_ex(extra, "w:profile:picture", [pic]), "picture").try(&.attrs["url"]?)
    rescue
      nil
    end

    def blocklist : Array(String)
      response = request("blocklist", [] of WANode, "get")
      children(child(response, "list")).map { |n| n.attrs["jid"] }
    end

    def revoke_invite_link(jid : String) : String
      response = request(GROUPS, [WANode.new("invite")], "set", jid)
      code = child(response, "invite").try(&.attrs["code"]?) || raise "no invite code"
      "https://chat.whatsapp.com/#{code}"
    end
  end
end
