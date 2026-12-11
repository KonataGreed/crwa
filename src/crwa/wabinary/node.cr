module Crwa
  class WANode
    property tag : String
    property attrs : Hash(String, String)
    property content : Bytes | Array(WANode) | String | Nil

    def initialize(@tag, @attrs = {} of String => String, @content = nil)
    end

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
end
