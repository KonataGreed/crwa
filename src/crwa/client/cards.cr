require "../messages/cards"

module Crwa
  class Client
    def build_image_message(path : String) : Bytes
      up = upload(:image, read_bytes(path))
      l = LAYOUT[:image]
      f = ArmBuilder.new
      f.string_field(1, up.url)
      f.string_field(l.mime, CR.mime_for(path))
      f.bytes_field(l.sha, up.sha)
      f.varint_field(l.len, up.length)
      f.bytes_field(l.key, up.key)
      f.bytes_field(l.enc, up.enc_sha)
      f.string_field(l.path, up.path)
      f.to_slice
    end

    def send_card(to : String, text : String, context : Bytes? = nil) : String
      send_message(to, Cards.text(text, context))
    end

    def send_channel_card(to : String, text : String, jid : String, name : String) : String
      send_card(to, text, Cards.channel_context(jid, name))
    end

    def send_fake_reply(to : String, text : String, quoted_text : String, sender : String,
                        id : String = CR.message_id) : String
      send_card(to, text, Cards.quote_context(id, CR.bare(sender), quoted_text))
    end

    def send_menu_list(to : String, text : String, footer : String, button : String,
                       sections : Array(ListSection), image : String? = nil, context : Bytes? = nil) : String
      header = image.try { |path| build_image_message(path) }
      send_message(to, Cards.menu(text, footer, button, sections, header, context), nodes: BUTTON_NODES)
    end
  end
end
