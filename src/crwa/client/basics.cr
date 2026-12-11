module Crwa
  class WANode
    def dump : String
      a = attrs.map { |k, v| " #{k}=#{v}" }.join
      body = case c = content
             when Bytes         then "[#{c.size}B #{c.hexstring[0, 16]}]"
             when String        then c.inspect
             when Array(WANode) then c.map(&.dump).join
             else                    ""
             end
      "<#{tag}#{a}>#{body}</#{tag}>"
    end
  end

  class Client
    private def rotate_qr(pd : WANode, keys : Array(String))
      refs = children(pd).select { |n| n.tag == "ref" }.map do |n|
        c = n.content
        c.is_a?(Bytes) ? String.new(c) : c.to_s
      end
      current = @sock
      spawn do
        refs.each_with_index do |ref, i|
          break unless @sock == current && @jid.empty?
          @on_qr.try &.call("#{ref},#{keys.join(",")}")
          sleep (i == 0 ? 60 : 20).seconds
        end
      end
    end

    def reply_quoted(msg : Message, text : String) : String
      quoted = ArmBuilder.new
      quoted.string_field(1, msg.text)
      ctx = ArmBuilder.new
      ctx.string_field(1, msg.id)
      ctx.string_field(2, msg.sender.sub(/:\d+@/, "@"))
      ctx.message_field(3, quoted.to_slice)
      ext = ArmBuilder.new
      ext.string_field(1, text)
      ext.message_field(17, ctx.to_slice)
      m = ArmBuilder.new
      m.message_field(6, ext.to_slice)
      send_message(msg.chat, m.to_slice)
    end

    def logout
      attrs = {"to" => SERVER, "type" => "set", "xmlns" => "md", "id" => Random::Secure.hex(8)}
      send_node(WANode.new("iq", attrs, [WANode.new("remove-companion-device", {"jid" => @jid, "reason" => "user_initiated"})]))
      sleep 1.second
      disconnect
      Dir.glob("#{@session}*").each { |f| File.delete(f) }
    end
  end
end
