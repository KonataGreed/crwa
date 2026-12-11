require "../proto/builder"
require "./interactive"

module Crwa
  module Cards
    def self.channel_context(jid : String, name : String, server_id : Int32 = 100) : Bytes
      news = ArmBuilder.new
      news.string_field(1, jid)
      news.varint_field(2, server_id)
      news.string_field(3, name)
      info = ArmBuilder.new
      info.varint_field(21, 1)
      info.bool_field(22, true)
      info.message_field(43, news.to_slice)
      info.to_slice
    end

    def self.quote_context(id : String, sender : String, text : String) : Bytes
      quoted = ArmBuilder.new
      quoted.string_field(1, text)
      ctx = ArmBuilder.new
      ctx.string_field(1, id)
      ctx.string_field(2, sender)
      ctx.message_field(3, quoted.to_slice)
      ctx.to_slice
    end

    def self.text(text : String, context : Bytes? = nil) : Bytes
      ext = ArmBuilder.new
      ext.string_field(1, text)
      context.try { |c| ext.message_field(17, c) }
      wrap = ArmBuilder.new
      wrap.message_field(6, ext.to_slice)
      wrap.to_slice
    end

    def self.menu(text : String, footer : String, button : String, sections : Array(ListSection),
                  header : Bytes? = nil, context : Bytes? = nil) : Bytes
      raise ArgumentError.new("a list needs at least one section") if sections.empty?
      raise ArgumentError.new("every section needs at least one row") if sections.any? { |s| s.rows.empty? }
      total = sections.sum { |s| s.rows.size }
      raise ArgumentError.new("a list takes at most #{Interactive::MAX_ROWS} rows, got #{total}") if total > Interactive::MAX_ROWS

      flow = ArmBuilder.new
      flow.string_field(1, "single_select")
      flow.string_field(2, Interactive.list_json(button, sections))
      native = ArmBuilder.new
      native.message_field(1, flow.to_slice)

      body = ArmBuilder.new
      header.try do |image|
        head = ArmBuilder.new
        head.message_field(4, image)
        head.bool_field(5, true)
        body.message_field(1, head.to_slice)
      end
      content = ArmBuilder.new
      content.string_field(1, text)
      body.message_field(2, content.to_slice)
      foot = ArmBuilder.new
      foot.string_field(1, footer)
      body.message_field(3, foot.to_slice)
      body.message_field(6, native.to_slice)
      context.try { |c| body.message_field(15, c) }

      message = ArmBuilder.new
      message.message_field(45, body.to_slice)
      message.to_slice
    end
  end
end
