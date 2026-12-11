module Crwa
  struct Message
    # Command name when the text starts with the prefix, e.g. "ping" for "!ping 1 2"
    def command(prefix : String = "!") : String?
      CR.parse_command(@text, prefix).try(&.[0])
    end

    # Command arguments, "quoted text" stays together
    def args(prefix : String = "!") : Array(String)
      CR.parse_command(@text, prefix).try(&.[1]) || [] of String
    end

    # Sender phone number, digits only
    def number : String
      CR.phone(@sender)
    end

    def media? : Bool
      !@media.nil?
    end

    def broadcast? : Bool
      CR.broadcast?(@chat)
    end

    # JIDs written as @number in the text
    def mentioned_jids : Array(String)
      CR.mentioned_jids(@text)
    end

    def age : Time::Span
      Time.utc - @time
    end
  end

  class Client
    class Waiter
      getter chat : String
      getter sender : String?
      getter channel : Channel(Message)

      def initialize(@chat : String, @sender : String?)
        @channel = Channel(Message).new(1)
      end
    end

    @waiters = [] of Waiter
    @on_error : (Exception ->)?

    # Fires when an on_message handler raises
    def on_error(&block : Exception ->)
      @on_error = block
    end

    # Sends long text as several messages
    def send_long(to : String, text : String, size : Int32 = 4000, gap : Time::Span = 600.milliseconds) : Array(String)
      ids = [] of String
      CR.chunk(text, size).each_with_index do |part, i|
        sleep gap if i > 0
        ids << send_text(to, part)
      end
      ids
    end

    # Shows "typing..." for a while, then stops
    def typing(chat : String, duration : Time::Span = 1.second) : Nil
      send_chat_state(chat, "composing")
      sleep duration
      send_chat_state(chat, "paused")
    end

    # Human-like reply: marks read, types for a moment, then sends
    def say(msg : Message, text : String) : String
      mark_read(msg) unless msg.from_me?
      typing(msg.chat, CR.typing_time(text))
      reply(msg, text)
    end

    # Message to your own chat
    def send_self(text : String) : String
      raise "not logged in" if @jid.empty?
      send_text(CR.bare(@jid), text)
    end

    # Sends the same text to many chats, spaced out. Returns chat => message id for the ones that worked
    def broadcast(targets : Array(String), text : String, gap : Time::Span = 2.seconds) : Hash(String, String)
      throttle = Throttle.new(gap)
      sent = {} of String => String
      targets.each do |target|
        throttle.wait
        begin
          sent[target] = send_text(target, text)
        rescue ex
          Trace.warn "broadcast to #{target} failed: #{ex.message}"
        end
      end
      sent
    end

    def members(group : String) : Array(String)
      group_info(group).participants.map(&.jid)
    end

    def admins(group : String) : Array(String)
      group_info(group).participants.select(&.admin).map(&.jid)
    end

    def admin?(group : String, jid : String) : Bool
      group_info(group).participants.any? { |p| p.admin && CR.same_user?(p.jid, jid) }
    end

    def add_members(group : String, people : Array(String))
      update_participants(group, "add", people)
    end

    def kick(group : String, people : Array(String))
      update_participants(group, "remove", people)
    end

    def promote(group : String, people : Array(String))
      update_participants(group, "promote", people)
    end

    def demote(group : String, people : Array(String))
      update_participants(group, "demote", people)
    end

    # Waits for the next message in a chat (optionally from one sender). nil on timeout.
    # The message is delivered here and not to on_message
    def wait_for(chat : String, sender : String? = nil, wait : Time::Span = 30.seconds) : Message?
      waiter = Waiter.new(CR.jid(chat), sender.try { |s| CR.user(s) })
      @waiters << waiter
      begin
        select
        when message = waiter.channel.receive
          message
        when timeout(wait)
          nil
        end
      ensure
        @waiters.delete(waiter)
      end
    end

    # Sends a question and waits for the answer
    def ask(chat : String, question : String, sender : String? = nil, wait : Time::Span = 30.seconds) : Message?
      send_text(chat, question)
      wait_for(chat, sender, wait)
    end

    private def deliver_to_waiter(message : Message) : Bool
      user = CR.user(message.sender)
      waiter = @waiters.find { |w| w.chat == message.chat && (w.sender.nil? || w.sender == user) }
      return false unless waiter
      @waiters.delete(waiter)
      waiter.channel.send(message)
      true
    end
  end
end
