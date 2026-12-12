require "../messages/outgoing"

module Crwa
  class Client
    def send(to : String, text : String? = nil, **options) : String
      kind = Outgoing.kind!(text, **options)
      case kind
      when :text
        send_plain(to, text.not_nil!, options[:mentions]?.as?(Array(String)), options[:quoted]?.as?(Message))
      when :image
        send_file(to, need_str(options[:image]?.as?(String), "image"), text || options[:caption]?.as?(String), :image)
      when :video
        send_file(to, need_str(options[:video]?.as?(String), "video"), text || options[:caption]?.as?(String), :video, false, options[:gif]?.as?(Bool) || false)
      when :audio
        send_audio(to, need_str(options[:audio]?.as?(String), "audio"), options[:voice]?.as?(Bool) || false)
      when :document
        send_document(to, need_str(options[:document]?.as?(String), "document"), text || options[:caption]?.as?(String))
      when :sticker
        path = need_str(options[:sticker]?.as?(String), "sticker")
        path.ends_with?(".webp") ? send_sticker(to, path) : send_sticker_from(to, path)
      when :location
        loc = options[:location]?.as?(Tuple(Float64, Float64)) || raise ArgumentError.new("location takes {lat, lng}")
        send_location(to, loc[0], loc[1], options[:name]?.as?(String), options[:address]?.as?(String))
      when :contact
        send_contact(to, need_str(options[:name]?.as?(String), "name"), need_str(options[:contact]?.as?(String), "contact"))
      when :poll
        choices = options[:choices]?.as?(Array(String)) || raise ArgumentError.new("choices: takes an Array of Strings")
        send_poll(to, need_str(options[:poll]?.as?(String), "poll"), choices, options[:selectable]?.as?(Int32) || 1)
      when :buttons
        buttons = options[:buttons]?.as?(Hash(String, String)) || raise ArgumentError.new("buttons: takes a Hash of id => label")
        send_buttons(to, text.not_nil!, buttons, options[:footer]?.as?(String))
      when :list
        sections = options[:list]?.as?(Array(ListSection)) || raise ArgumentError.new("list: takes an Array of ListSection")
        send_list(to, need_str(options[:title]?.as?(String), "title"), text.not_nil!, need_str(options[:button]?.as?(String), "button"), sections, options[:footer]?.as?(String))
      when :react
        msg = options[:on]?.as?(Message) || raise ArgumentError.new("on: takes a Message")
        react(to, msg.id, need_str(options[:react]?.as?(String), "react"), msg.from_me?, participant_of(msg))
      when :edit
        msg = options[:edit]?.as?(Message) || raise ArgumentError.new("edit: takes a Message")
        edit_message(to, msg.id, text.not_nil!)
      when :forward
        forward(to, options[:forward]?.as?(Message) || raise ArgumentError.new("forward: takes a Message"))
      when :delete
        msg = options[:delete]?.as?(Message) || raise ArgumentError.new("delete: takes a Message")
        delete_message(to, msg.id, participant_of(msg))
      when :native
        buttons = options[:native]?.as?(Array(NativeButton)) || raise ArgumentError.new("native: takes an Array of NativeButton")
        send_native(to, text.not_nil!, buttons, options[:footer]?.as?(String), options[:title]?.as?(String), options[:header]?.as?(String))
      when :carousel
        cards = options[:carousel]?.as?(Array(CarouselCard)) || raise ArgumentError.new("carousel: takes an Array of CarouselCard")
        send_carousel(to, text.not_nil!, cards, options[:footer]?.as?(String))
      when :pin
        msg = options[:pin]?.as?(Message) || raise ArgumentError.new("pin: takes a Message")
        pin_message(to, msg.id, msg.from_me?, participant_of(msg), options[:duration]?.as?(Int32) || Rich::PIN_WEEK)
      when :unpin
        msg = options[:unpin]?.as?(Message) || raise ArgumentError.new("unpin: takes a Message")
        unpin_message(to, msg.id, msg.from_me?, participant_of(msg))
      else
        raise ArgumentError.new("unknown kind #{kind}")
      end
    end

    private def send_plain(to : String, text : String, mentions : Array(String)?, quoted : Message?) : String
      if mentions
        send_mentions(to, text, mentions)
      elsif quoted
        send_quoted_text(to, quoted, text)
      else
        send_text(to, text)
      end
    end

    private def send_quoted_text(to : String, msg : Message, text : String) : String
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
      send_message(to, m.to_slice)
    end

    private def participant_of(msg : Message) : String?
      msg.group? && !msg.from_me? ? msg.sender.sub(/:\d+@/, "@") : nil
    end

    private def need_str(value : String?, name : String) : String
      value || raise ArgumentError.new("#{name} is required")
    end
  end
end
