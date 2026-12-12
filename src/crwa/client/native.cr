require "../messages/native"

module Crwa
  class Client
    def send_native(to : String, text : String, buttons : Array(NativeButton), footer : String? = nil,
                    title : String? = nil, image : String? = nil, context : Bytes? = nil,
                    nodes : Array(WANode) = BUTTON_NODES) : String
      header = image.try { |path| build_image_message(path) }
      message = Native.message(text, buttons, footer, title, header, context)
      send_message(to, message, "text", nil, {} of String => String, nodes)
    end

    def carousel_card(body : String, buttons : Array(NativeButton), footer : String? = nil,
                      title : String? = nil, image : String? = nil) : CarouselCard
      CarouselCard.new(body, buttons, footer, title, image.try { |path| build_image_message(path) })
    end

    def send_carousel(to : String, text : String, cards : Array(CarouselCard), footer : String? = nil,
                      context : Bytes? = nil, nodes : Array(WANode) = BUTTON_NODES) : String
      message = Native.carousel(text, cards, footer, context)
      send_message(to, message, "text", nil, {} of String => String, nodes)
    end
  end
end
