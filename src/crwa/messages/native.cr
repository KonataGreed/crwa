require "json"
require "../proto/builder"
require "./interactive"

module Crwa
  record NativeButton, name : String, params : String
  record CarouselCard, body : String, buttons : Array(NativeButton), footer : String? = nil,
    title : String? = nil, image : Bytes? = nil

  module Native
    MAX_BUTTONS = 10
    MAX_CARDS   = 10

    def self.quick_reply(text : String, id : String) : NativeButton
      need(text, "label")
      need(id, "id")
      button("quick_reply", {"display_text" => text, "id" => id})
    end

    def self.url(text : String, link : String) : NativeButton
      need(text, "label")
      need(link, "url")
      button("cta_url", {"display_text" => text, "url" => link, "merchant_url" => link})
    end

    def self.copy(text : String, code : String) : NativeButton
      need(text, "label")
      need(code, "code")
      button("cta_copy", {"display_text" => text, "copy_code" => code})
    end

    def self.phone(text : String, number : String) : NativeButton
      need(text, "label")
      need(number, "phone number")
      button("cta_call", {"display_text" => text, "phone_number" => number})
    end

    def self.location(text : String = "Send location") : NativeButton
      need(text, "label")
      button("send_location", {"display_text" => text})
    end

    def self.select(button_text : String, sections : Array(ListSection)) : NativeButton
      need(button_text, "label")
      raise ArgumentError.new("a list needs at least one section") if sections.empty?
      raise ArgumentError.new("every section needs at least one row") if sections.any? { |s| s.rows.empty? }
      total = sections.sum { |s| s.rows.size }
      raise ArgumentError.new("a list takes at most #{Interactive::MAX_ROWS} rows, got #{total}") if total > Interactive::MAX_ROWS
      NativeButton.new("single_select", Interactive.list_json(button_text, sections))
    end

    def self.flow(buttons : Array(NativeButton)) : Bytes
      raise ArgumentError.new("use 1 to #{MAX_BUTTONS} buttons") unless (1..MAX_BUTTONS).includes?(buttons.size)
      native = ArmBuilder.new
      buttons.each do |b|
        one = ArmBuilder.new
        one.string_field(1, b.name)
        one.string_field(2, b.params)
        native.message_field(1, one.to_slice)
      end
      native.to_slice
    end

    def self.interactive(text : String, buttons : Array(NativeButton), footer : String? = nil,
                         title : String? = nil, image : Bytes? = nil, context : Bytes? = nil) : Bytes
      need(text, "body text")
      body = ArmBuilder.new
      if title || image
        head = ArmBuilder.new
        title.try { |t| head.string_field(1, t) }
        image.try { |i| head.message_field(4, i) }
        head.bool_field(5, true) if image
        body.message_field(1, head.to_slice)
      end
      content = ArmBuilder.new
      content.string_field(1, text)
      body.message_field(2, content.to_slice)
      footer.try do |line|
        foot = ArmBuilder.new
        foot.string_field(1, line)
        body.message_field(3, foot.to_slice)
      end
      body.message_field(6, flow(buttons))
      context.try { |c| body.message_field(15, c) }
      body.to_slice
    end

    def self.message(text : String, buttons : Array(NativeButton), footer : String? = nil,
                     title : String? = nil, image : Bytes? = nil, context : Bytes? = nil) : Bytes
      wrap(interactive(text, buttons, footer, title, image, context))
    end

    def self.carousel(text : String, cards : Array(CarouselCard), footer : String? = nil,
                      context : Bytes? = nil) : Bytes
      need(text, "body text")
      raise ArgumentError.new("a carousel takes 1 to #{MAX_CARDS} cards") unless (1..MAX_CARDS).includes?(cards.size)

      list = ArmBuilder.new
      cards.each do |card|
        list.message_field(1, interactive(card.body, card.buttons, card.footer, card.title, card.image))
      end
      list.varint_field(2, 1)

      body = ArmBuilder.new
      content = ArmBuilder.new
      content.string_field(1, text)
      body.message_field(2, content.to_slice)
      footer.try do |line|
        foot = ArmBuilder.new
        foot.string_field(1, line)
        body.message_field(3, foot.to_slice)
      end
      body.message_field(7, list.to_slice)
      context.try { |c| body.message_field(15, c) }
      wrap(body.to_slice)
    end

    private def self.wrap(body : Bytes) : Bytes
      message = ArmBuilder.new
      message.message_field(45, body)
      message.to_slice
    end

    private def self.button(name : String, params : Hash(String, String)) : NativeButton
      NativeButton.new(name, params.to_json)
    end

    private def self.need(value : String, what : String) : Nil
      raise ArgumentError.new("#{what} is required") if value.empty?
    end
  end
end
