module Crwa
  record Participant, jid : String, admin : Bool, phone : String = ""
  record Group, jid : String, subject : String, participants : Array(Participant),
    owner : String = "", created : Time? = nil, description : String = "", announce : Bool = false,
    locked : Bool = false, ephemeral : Int32 = 0, join_approval : Bool = false do
    def self.from_node(node : WANode) : Group
      id = node.attrs["id"]
      kids = node.content.as?(Array(WANode)) || [] of WANode
      people = kids.select { |n| n.tag == "participant" }.map do |p|
        Participant.new(p.attrs["jid"], !p.attrs["type"]?.nil?, p.attrs["phone_number"]? || "")
      end
      body = kids.find { |n| n.tag == "description" }.try { |d| d.content.as?(Array(WANode)).try(&.find { |n| n.tag == "body" }) }
      approval = kids.find { |n| n.tag == "membership_approval_mode" }
        .try { |m| m.content.as?(Array(WANode)).try(&.find { |n| n.tag == "group_join" }) }
      new(id.includes?('@') ? id : "#{id}@g.us", node.attrs["subject"]? || "", people,
        node.attrs["creator"]? || "",
        node.attrs["creation"]?.try(&.to_i64?).try { |t| Time.unix(t) },
        body.try { |b| text_of(b) } || "",
        kids.any? { |n| n.tag == "announcement" },
        kids.any? { |n| n.tag == "locked" },
        kids.find { |n| n.tag == "ephemeral" }.try(&.attrs["expiration"]?).try(&.to_i?) || 0,
        approval.try(&.attrs["state"]?) == "on")
    end

    private def self.text_of(node : WANode) : String
      case content = node.content
      when String then content
      when Bytes  then String.new(content)
      else             ""
      end
    end

    def admins : Array(Participant)
      participants.select(&.admin)
    end

    def member?(jid : String) : Bool
      participants.any? { |p| CR.same_user?(p.jid, jid) }
    end

    def admin?(jid : String) : Bool
      participants.any? { |p| p.admin && CR.same_user?(p.jid, jid) }
    end

    def owner?(jid : String) : Bool
      !owner.empty? && CR.same_user?(owner, jid)
    end

    def size : Int32
      participants.size
    end
  end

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

    def update_participants(jid : String, action : String, members : Array(String))
      people = members.map { |m| WANode.new("participant", {"jid" => m.includes?('@') ? m : "#{m.gsub(/\D/, "")}#{SERVER}"}) }
      request(GROUPS, [WANode.new(action, content: people)], "set", jid)
      @groups.delete(jid)
    end

    private def parse_group(node : WANode) : Group
      group = Group.from_node(node)
      group.participants.each { |p| remember_lid(p.jid, p.phone) unless p.phone.empty? }
      group
    end

    private def group_content(group : String, message : Bytes, mediatype : String?,
                              members : Array(String)? = nil) : {Array(WANode), Bool, Array(String)}
      list = members || group_info(group).participants.map(&.jid)
      devices = ready_devices(fetch_devices(list))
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
