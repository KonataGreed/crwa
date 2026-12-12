module Crwa
  record CallEvent, id : String, from : String, status : String, video : Bool, time : Time, group : String? = nil do
    def self.from_node(node : WANode) : CallEvent?
      info = (node.content.as?(Array(WANode)) || [] of WANode).first? || return nil
      from = node.attrs["from"]? || return nil
      id = info.attrs["call-id"]? || node.attrs["id"]? || return nil
      time = node.attrs["t"]?.try(&.to_i64?).try { |t| Time.unix(t) } || Time.utc
      video = (info.content.as?(Array(WANode)) || [] of WANode).any? { |n| n.tag == "video" }
      new(id, info.attrs["call-creator"]? || from, info.tag, video, time, info.attrs["group-jid"]?)
    end

    def offer? : Bool
      status == "offer"
    end
  end

  class Client
    @on_call : (CallEvent ->)?

    property reject_calls : Bool = false

    def on_call(&block : CallEvent ->)
      @on_call = block
    end

    def reject_call(id : String, from : String)
      reject = WANode.new("reject", {"call-id" => id, "call-creator" => from, "count" => "0"})
      send_node(WANode.new("call", {"from" => @jid, "to" => from, "id" => Random::Secure.hex(8)}, [reject]))
    end

    def reject_call(call : CallEvent)
      reject_call(call.id, call.from)
    end

    private def handle_call(node : WANode)
      event = CallEvent.from_node(node) || return
      ack = {"class" => "call", "to" => node.attrs["from"], "type" => event.status}
      node.attrs["id"]?.try { |id| ack["id"] = id }
      send_node(WANode.new("ack", ack))
      dispatch("on_call") { @on_call.try &.call(event) }
      reject_call(event) if @reject_calls && event.offer?
    end
  end
end
