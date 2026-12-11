module Crwa
  record Community, jid : String, name : String, groups : Array(String)

  class Client
    # Read only. Metadata for one community, from the same w:g2 query as group_info.
    # Groups are not filled in here; use communities for those.
    def community_info(jid : String) : Community
      response = request(GROUPS, [WANode.new("query", {"request" => "interactive"})], to: jid)
      node = child(response, "group") || raise "invalid community response"
      raise ArgumentError.new("#{jid} is not a community") unless community_node?(node)
      id = node.attrs["id"]
      Community.new(id.includes?('@') ? id : "#{id}@g.us", node.attrs["subject"]? || "", [] of String)
    end

    def community?(jid : String) : Bool
      community_info(jid)
      true
    rescue ArgumentError
      false
    end

    # Read only. Lists the communities you are in, with the groups linked to each one.
    # Linked groups are the group nodes that carry a linked_parent child with the community's jid.
    def communities : Array(Community)
      query = WANode.new("participating", content: [WANode.new("participants"), WANode.new("description")])
      response = request(GROUPS, [query], to: "g.us")
      nodes = children(child(response, "groups")).select { |n| n.tag == "group" }
      linked = nodes.compact_map do |n|
        lp = children(n).find { |c| c.tag == "linked_parent" }
        next unless lp
        parent_jid = lp.attrs["jid"]?
        next unless parent_jid
        {parent_jid, parse_group(n).jid}
      end
      nodes.select { |n| community_node?(n) }.map do |n|
        id = n.attrs["id"]
        jid = id.includes?('@') ? id : "#{id}@g.us"
        groups = linked.select { |parent, _| parent == jid }.map { |_, group| group }
        Community.new(jid, n.attrs["subject"]? || "", groups)
      end
    end

    private def community_node?(node : WANode) : Bool
      children(node).any? { |n| n.tag == "parent" }
    end
  end
end
