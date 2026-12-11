module Crwa
  record HistoryMessage, id : String, chat : String, sender : String, from_me : Bool,
    text : String, media : Media?, time : Time

  record HistoryChat, id : String, messages : Array(HistoryMessage)

  record History, kind : Int32, progress : Int32, chats : Array(HistoryChat), names : Hash(String, String)

  class Client
    @on_history : (History ->)?
    @names = {} of String => String

    def on_history(&block : History ->)
      @on_history = block
    end

    def history=(value : Bool)
      ClientPayload.history = value
    end

    def name_for(jid : String) : String?
      @names[cr.bare(jid)]?
    end

    private def learn_name(node : WANode)
      notify = node.attrs["notify"]? || return
      who = node.attrs["participant"]? || node.attrs["from"]? || return
      @names[cr.bare(who)] = notify
    end

    private def history_notice(msg : Hash(Int32, Bytes)) : Bool
      protocol = msg[12]? || return false
      notice = Arm.decode(protocol)[6]? || return false
      spawn do
        process_history(notice)
      rescue ex
        Trace.error "history sync failed: #{ex.message}"
        @on_error.try &.call(ex)
      end
      true
    end

    private def process_history(notice : Bytes)
      return unless @on_history
      fields = Arm.fields(notice)
      key = fields[3]?.try(&.as?(Bytes))
      path = fields[5]?.try(&.as?(Bytes))
      inline = fields[11]?.try(&.as?(Bytes))
      kind = Arm.uint(fields, 6).to_i32
      raw = if inline && !inline.empty?
              inline
            elsif key && path
              Media.new(:history, "", key, String.new(path), nil).download
            else
              return
            end
      history = parse_history(inflate(raw), kind)
      @on_history.try &.call(history)
    end

    private def inflate(data : Bytes) : Bytes
      io = IO::Memory.new
      Compress::Zlib::Reader.open(IO::Memory.new(data)) { |z| IO.copy(z, io) }
      io.to_slice
    end

    private def parse_history(data : Bytes, fallback : Int32) : History
      fields = cr.unpb(data)
      kind = Pb.find(fields, 1).try(&.int.to_i32) || fallback
      progress = Pb.find(fields, 6).try(&.int.to_i32) || 0
      chats = Pb.all(fields, 2).compact_map { |f| history_chat(f.bytes) }
      names = {} of String => String
      Pb.all(fields, 7).each do |f|
        item = f.message
        id = Pb.find(item, 1).try(&.string) || next
        name = Pb.find(item, 2).try(&.string) || next
        names[cr.bare(id)] = name
        @names[cr.bare(id)] = name
      end
      History.new(kind, progress, chats, names)
    end

    private def history_chat(raw : Bytes) : HistoryChat?
      fields = cr.unpb(raw)
      id = Pb.find(fields, 1).try(&.string) || return nil
      messages = Pb.all(fields, 2).compact_map { |f| history_message(id, f.bytes) }
      HistoryChat.new(id, messages)
    rescue
      nil
    end

    private def history_message(chat : String, raw : Bytes) : HistoryMessage?
      wrapper = Pb.find(cr.unpb(raw), 1) || return nil
      info = cr.unpb(wrapper.bytes)
      key = Pb.find(info, 1).try(&.message) || return nil
      id = Pb.find(key, 3).try(&.string) || return nil
      from_me = Pb.find(key, 2).try(&.bool) || false
      sender = Pb.find(info, 5).try(&.string) || Pb.find(key, 4).try(&.string) || (from_me ? @jid : chat)
      body = Pb.find(info, 2).try(&.bytes) || return nil
      msg = unwrap(body)
      media, caption = parse_media(msg)
      text = string(msg, 1) || msg[6]?.try { |x| string(Arm.decode(x), 1) } || caption
      return nil unless text || media
      time = Time.unix(Pb.find(info, 3).try(&.int) || 0_i64)
      HistoryMessage.new(id, chat, sender, from_me, text || "", media, time)
    rescue
      nil
    end
  end
end
