require "./binary/encoder"

module Crwa
  # Builds the outgoing <message> stanza.
  #
  # `content` already holds the payload (<participants> with the encrypted <to> nodes,
  # <enc>, <plaintext>, ...). The device identity and caller-supplied `extra` nodes are
  # appended after it. Encrypted <to> nodes must only live inside <participants>:
  # repeating them directly under <message> makes the server answer with error 479.
  def self.message_stanza(attrs : Hash(String, String), content : Array(WANode),
                          identity : Bytes?, extra : Array(WANode)) : WANode
    body = content.dup
    identity.try { |bytes| body << WANode.new("device-identity", content: bytes) }
    body.concat(extra)
    WANode.new("message", attrs, body)
  end
end
