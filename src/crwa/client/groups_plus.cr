module Crwa
  class Client
    def member?(group : String, jid : String) : Bool
      group_info(group).member?(jid)
    end

    def bot_admin?(group : String) : Bool
      group_info(group).participants.any? { |p| p.admin && mine?(p.jid) }
    end

    def refresh_group(jid : String) : Group
      @groups.delete(jid)
      group_info(jid)
    end

    def common_groups(jid : String) : Array(Group)
      groups.select(&.member?(jid))
    end

    def mention_jid(jid : String) : String
      phone_for(jid) || jid
    end

    def mention_text(jid : String) : String
      CR.mention(mention_jid(jid))
    end

    def tag_admins(group : String, text : String = "") : String
      people = admins(group).map { |j| mention_jid(j) }
      raise ArgumentError.new("the group has no admins") if people.empty?
      tags = people.map { |j| CR.mention(j) }.join(' ')
      send_mentions(group, text.empty? ? tags : "#{text}\n#{tags}", people)
    end

    def random_member(group : String, include_me : Bool = false) : String?
      list = members(group)
      list = list.reject { |jid| mine?(jid) } unless include_me
      list.empty? ? nil : list.sample
    end

    def group_summary(jid : String) : String
      group = group_info(jid)
      data = {"Subject" => group.subject, "Members" => group.size.to_s, "Admins" => group.admins.size.to_s}
      data["Owner"] = CR.mention(group.owner) unless group.owner.empty?
      group.created.try { |time| data["Created"] = CR.stamp(time, "%Y-%m-%d") }
      data["Description"] = CR.truncate(group.description, 200) unless group.description.empty?
      data["Messages"] = "only admins" if group.announce
      data["Settings"] = "only admins edit" if group.locked
      data["Disappearing"] = CR.human_duration(group.ephemeral.seconds) if group.ephemeral > 0
      data["Join approval"] = "on" if group.join_approval
      CR.pairs(data)
    end
  end
end
