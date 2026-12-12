module Crwa
  class Client
    private def participant_nodes(members : Array(String)) : Array(WANode)
      CR.jids(members).map { |jid| WANode.new("participant", {"jid" => jid}) }
    end

    def create_community(name : String, description : String = "") : Group
      raise ArgumentError.new("a community needs a name") if name.empty?
      parent = WANode.new("parent", {"default_membership_approval_mode" => "request_required"})
      nodes = [parent]
      unless description.empty?
        body = WANode.new("body", content: description)
        nodes << WANode.new("description", {"id" => Random::Secure.hex(4).upcase}, [body])
      end
      create = WANode.new("create", {"subject" => name, "key" => Random::Secure.hex(8)}, nodes)
      response = request(GROUPS, [create], "set", "g.us")
      group = parse_group(child(response, "group") || raise "community was not created")
      @groups[group.jid] = group
    end

    def create_community_group(community : String, subject : String, members : Array(String) = [] of String) : Group
      raise ArgumentError.new("a group needs a subject") if subject.empty?
      nodes = participant_nodes(members)
      nodes << WANode.new("linked_parent", {"jid" => community})
      create = WANode.new("create", {"subject" => subject, "key" => Random::Secure.hex(8)}, nodes)
      response = request(GROUPS, [create], "set", "g.us")
      group = parse_group(child(response, "group") || raise "group was not created")
      @groups[group.jid] = group
    end

    def link_group(community : String, group : String)
      link = WANode.new("link", {"link_type" => "sub_group"}, [WANode.new("group", {"jid" => group})])
      request(GROUPS, [WANode.new("links", content: [link])], "set", community)
    end

    def unlink_group(community : String, group : String)
      node = WANode.new("unlink", {"unlink_type" => "sub_group"}, [WANode.new("group", {"jid" => group})])
      request(GROUPS, [node], "set", community)
    end
  end
end
