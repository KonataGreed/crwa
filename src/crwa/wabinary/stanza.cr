require "./node"

module Crwa
  def self.message_stanza(attrs : Hash(String, String), content : Array(WANode),
                          identity : Bytes?, extra : Array(WANode)) : WANode
    body = content.dup
    identity.try { |bytes| body << WANode.new("device-identity", content: bytes) }
    body.concat(extra)
    WANode.new("message", attrs, body)
  end
end
