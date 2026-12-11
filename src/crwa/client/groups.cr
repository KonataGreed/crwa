module Crwa
  record Participant, jid : String, admin : Bool
  record Group, jid : String, subject : String, participants : Array(Participant)

  class Client
    GROUPS = "w:g2"

    @groups = {} of String => Group

    def group_info(jid : String) : Group
      @groups[jid] ||= begin
        response = request(GROUPS, [WANode.new("query", {"request" => "interactive"})], to: jid)
        parse_group(child(response, "group") || raise "invalid group response")
      end
    end

    def groups : Array(Group)
      query = WANode.new("participating", content: [WANode.new("participants"), WANode.new("description")])
      response = request(GROUPS, [query], to: "g.us")
      children(child(response, "groups")).select { |n| n.tag == "group" }.map do |node|
        group = parse_group(node)
        @groups[group.jid] = group
      end
    end

    def create_group(subject : String, members : Array(String)) : Group
      people = members.map { |m| WANode.new("participant", {"jid" => m.includes?('@') ? m : "#{m.gsub(/\D/, "")}#{SERVER}"}) }
      create = WANode.new("create", {"subject" => subject, "key" => Random::Secure.hex(8)}, people)
      response = request(GROUPS, [create], "set", "g.us")
      group = parse_group(child(response, "group") || raise "group was not created")
      @groups[group.jid] = group
    end

    def leave_group(jid : String)
      id = jid.rchop("@g.us")
      request(GROUPS, [WANode.new("leave", content: [WANode.new("group", {"id" => id})])], "set", "g.us")
      @groups.delete(jid)
    end

    def set_subject(jid : String, subject : String)
      request(GROUPS, [WANode.new("subject", content: subject)], "set", jid)
      @groups.delete(jid)
    end

    # action: "add", "remove", "promote" o "demote"
    def update_participants(jid : String, action : String, members : Array(String))
      people = members.map { |m| WANode.new("participant", {"jid" => m.includes?('@') ? m : "#{m.gsub(/\D/, "")}#{SERVER}"}) }
      request(GROUPS, [WANode.new(action, content: people)], "set", jid)
      @groups.delete(jid)
    end

    private def parse_group(node : WANode) : Group
      id = node.attrs["id"]
      people = children(node).select { |n| n.tag == "participant" }.map do |p|
        Participant.new(p.attrs["jid"], !p.attrs["type"]?.nil?)
      end
      Group.new(id.includes?('@') ? id : "#{id}@g.us", node.attrs["subject"]? || "", people)
    end

    # Returns content, whether device-identity is needed, and the devices that received the sender key
    private def group_content(group : String, message : Bytes, mediatype : String?) : {Array(WANode), Bool, Array(String)}
      members = group_info(group).participants.map(&.jid)
      devices = ready_devices(fetch_devices(members))
      pending = devices.reject { |d| sender_keys.shared?(group, d) }

      distribution = ArmBuilder.new
      distribution.string_field(1, group)
      distribution.bytes_field(2, sender_keys.distribution(group))
      wrapper = ArmBuilder.new
      wrapper.message_field(2, distribution.to_slice)

      nodes, prekey = encrypt_for(pending, wrapper.to_slice, nil)
      content = [] of WANode
      content << WANode.new("participants", content: nodes) unless nodes.empty?
      content << enc_node("skmsg", sender_keys.encrypt(group, message), mediatype)
      {content, prekey, pending}
    end
  end
end
