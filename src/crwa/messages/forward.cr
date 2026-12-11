require "../proto/builder"

module Crwa
  module Forward
    def self.text_message(text : String) : Bytes
      raise ArgumentError.new("nothing to forward") if text.empty?
      ctx = ArmBuilder.new
      ctx.varint_field(21, 1)
      ctx.bool_field(22, true)
      ext = ArmBuilder.new
      ext.string_field(1, text)
      ext.message_field(17, ctx.to_slice)
      msg = ArmBuilder.new
      msg.message_field(6, ext.to_slice)
      msg.to_slice
    end
  end
end
