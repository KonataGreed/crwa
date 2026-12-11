require "../interactive"

module Crwa
  class Client
    # Experimental. Whether the receiving app renders these is up to WhatsApp.
    # `nodes` lets you attach extra stanza children (a <biz> node, for example).
    def send_buttons(to : String, text : String, buttons : Array(Button), footer : String? = nil,
                     nodes : Array(WANode) = [] of WANode) : String
      message = Interactive.buttons(text, buttons, footer)
      send_message(to, message.to_slice, "text", nil, {} of String => String, nodes)
    end

    def send_buttons(to : String, text : String, buttons : Hash(String, String), footer : String? = nil,
                     nodes : Array(WANode) = [] of WANode) : String
      send_buttons(to, text, buttons.map { |id, label| Button.new(id, label) }, footer, nodes)
    end

    def send_list(to : String, title : String, text : String, button : String, sections : Array(ListSection),
                  footer : String? = nil, nodes : Array(WANode) = [] of WANode) : String
      message = Interactive.list(title, text, button, sections, footer)
      send_message(to, message.to_slice, "text", nil, {} of String => String, nodes)
    end
  end
end
