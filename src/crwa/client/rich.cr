require "../messages/rich"

module Crwa
  record Reaction, id : String, chat : String, sender : String, emoji : String, from_me : Bool, time : Time do
    def removed? : Bool
      emoji.empty?
    end
  end

  record Revoked, id : String, chat : String, sender : String, time : Time, original : Message? = nil
  record Edited, id : String, chat : String, sender : String, text : String, time : Time, before : String? = nil

  class Client
    @on_reaction : (Reaction ->)?
    @on_revoke : (Revoked ->)?
    @on_edit : (Edited ->)?

    def on_reaction(&block : Reaction ->)
      @on_reaction = block
    end

    def on_revoke(&block : Revoked ->)
      @on_revoke = block
    end

    def on_edit(&block : Edited ->)
      @on_edit = block
    end

    private def event_origin(node : WANode) : {String, String, Bool, Time}
      from = node.attrs["from"]
      sender = node.attrs["participant"]? || from
      from_me = mine?(sender)
      chat = from.ends_with?("@g.us") ? from : (from_me ? node.attrs["recipient"]? : nil) || from
      {chat.sub(/:\d+@/, "@"), sender, from_me, Time.unix(node.attrs["t"].to_i64)}
    end

    private def emit_event(node : WANode, msg : Hash(Int32, Bytes)) : Bool
      if raw = msg[46]?
        pair = Rich.reaction(raw) || return false
        key, emoji = pair
        chat, sender, from_me, time = event_origin(node)
        reaction = Reaction.new(key.id, chat, sender, emoji, from_me, time)
        dispatch("on_reaction") { @on_reaction.try &.call(reaction) }
        return true
      end

      if raw = msg[50]?
        return emit_poll_vote(node, raw)
      end

      if raw = msg[12]?
        proto = Rich.protocol(raw) || return false
        chat, sender, _, time = event_origin(node)
        if proto.kind == :revoke
          revoked = Revoked.new(proto.key.id, chat, sender, time, cached_message(chat, proto.key.id))
          dispatch("on_revoke") { @on_revoke.try &.call(revoked) }
        else
          edited = Edited.new(proto.key.id, chat, sender, proto.text, time, cached_message(chat, proto.key.id).try(&.text))
          dispatch("on_edit") { @on_edit.try &.call(edited) }
        end
        return true
      end
      false
    end

    def send_view_once(to : String, path : String, caption : String? = nil) : String
      mime = CR.mime_for(path)
      kind = kind_of(mime)
      raise ArgumentError.new("view once takes an image or a video") unless kind == :image || kind == :video
      inner = media_message(kind, mime, upload(kind, read_bytes(path)), caption, nil, false, false, false)
      send_message(to, Rich.view_once(inner), "media", media_type(kind, false, false))
    end

    def send_link_preview(to : String, text : String, url : String, title : String,
                          description : String = "", thumbnail : String? = nil) : String
      thumb = thumbnail.try { |path| read_bytes(path) }
      send_message(to, Rich.link_preview(text, url, title, description, thumb))
    end

    def send_contacts(to : String, people : Array(Tuple(String, String)), display : String? = nil) : String
      label = display || (people.size == 1 ? people.first[0] : "#{people.size} contacts")
      send_message(to, Rich.contacts(label, people))
    end

    def send_group_invite(to : String, group : String, name : String, caption : String? = nil) : String
      link = invite_link(group)
      send_message(to, Rich.group_invite(group, link.split('/').last, name, caption))
    end

    def pin_message(chat : String, id : String, from_me : Bool = false, participant : String? = nil,
                    duration : Int32 = Rich::PIN_WEEK) : String
      key = message_key(chat, id, from_me, participant)
      send_message(chat, Rich.pin(key, true, duration), "text", nil, {"edit" => "2"})
    end

    def pin_message(msg : Message, duration : Int32 = Rich::PIN_WEEK) : String
      pin_message(msg.chat, msg.id, msg.from_me?, participant_of(msg), duration)
    end

    def unpin_message(chat : String, id : String, from_me : Bool = false, participant : String? = nil) : String
      key = message_key(chat, id, from_me, participant)
      send_message(chat, Rich.pin(key, false), "text", nil, {"edit" => "2"})
    end

    def unpin_message(msg : Message) : String
      unpin_message(msg.chat, msg.id, msg.from_me?, participant_of(msg))
    end

    def mention_all(jid : String, text : String = "") : String
      people = group_info(jid).participants.map { |p| mention_jid(p.jid) }
      raise ArgumentError.new("the group has no participants") if people.empty?
      tags = people.map { |j| CR.mention(j) }.join(' ')
      send_mentions(jid, text.empty? ? tags : "#{text}\n#{tags}", people)
    end

    def set_member_add_mode(jid : String, everyone : Bool)
      request(GROUPS, [WANode.new("member_add_mode", content: everyone ? "all_member_add" : "admin_add")], "set", jid)
    end

    def set_join_approval(jid : String, on : Bool)
      mode = WANode.new("membership_approval_mode", content: [WANode.new("group_join", {"state" => on ? "on" : "off"})])
      request(GROUPS, [mode], "set", jid)
    end

    def join_requests(jid : String) : Array(String)
      response = request(GROUPS, [WANode.new("membership_approval_requests")], "get", jid)
      list = children(child(response, "membership_approval_requests"))
      list.select { |n| n.tag == "membership_approval_request" }.map { |n| n.attrs["jid"] }
    end

    def answer_join_requests(jid : String, people : Array(String), approve : Bool = true)
      list = CR.jids(people).map { |p| WANode.new("participant", {"jid" => p}) }
      action = WANode.new(approve ? "approve" : "reject", content: list)
      request(GROUPS, [WANode.new("membership_requests_action", content: [action])], "set", jid)
    end

    def set_group_ephemeral(jid : String, seconds : Int32)
      node = seconds > 0 ? WANode.new("ephemeral", {"expiration" => seconds.to_s}) : WANode.new("not_ephemeral")
      request(GROUPS, [node], "set", jid)
    end

    def set_profile_picture(jpeg : Bytes, jid : String? = nil)
      extra = jid && !mine?(jid) ? {"target" => jid} : {} of String => String
      pic = WANode.new("picture", {"type" => "image"}, jpeg)
      request_ex(extra, "w:profile:picture", [pic], "set")
    end
  end
end
