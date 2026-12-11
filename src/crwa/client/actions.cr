module Crwa
  class Client
    def mark_read(chat : String, ids : Array(String), sender : String? = nil)
      attrs = {"id" => ids.first, "to" => chat, "type" => "read", "t" => Time.utc.to_unix.to_s}
      sender.try { |s| attrs["participant"] = s }
      rest = ids[1..].map { |id| WANode.new("item", {"id" => id}) }
      list = rest.empty? ? nil : [WANode.new("list", content: rest)]
      send_node(WANode.new("receipt", attrs, list))
    end

    def mark_read(msg : Message)
      mark_read(msg.chat, [msg.id], msg.group? ? msg.sender : nil)
    end

    def send_presence(online : Bool = true)
      attrs = {"type" => online ? "available" : "unavailable"}
      attrs["name"] = @push_name unless @push_name.empty?
      send_node(WANode.new("presence", attrs))
    end

    def subscribe_presence(jid : String)
      send_node(WANode.new("presence", {"type" => "subscribe", "to" => jid}))
    end

    # state: "composing" or "paused"; voice: true for "recording audio"
    def send_chat_state(chat : String, state : String = "composing", voice : Bool = false)
      attrs = voice && state == "composing" ? {"media" => "audio"} : {} of String => String
      send_node(WANode.new("chatstate", {"to" => chat}, [WANode.new(state, attrs)]))
    end
  end
end
