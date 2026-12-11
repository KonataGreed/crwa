require "../messages/interactive"

module Crwa
  class Client
    # Required by WhatsApp for native_flow buttons and lists to render on modern clients.
    BUTTON_NODES = [WANode.new("biz", {} of String => String, [WANode.new("interactive", {"type" => "native_flow", "v" => "1"}, [WANode.new("native_flow", {"v" => "9", "name" => "mixed"})] of WANode)] of WANode)]

    def send_buttons(to : String, text : String, buttons : Array(Button), footer : String? = nil,
                     nodes : Array(WANode) = BUTTON_NODES) : String
      message = Interactive.buttons(text, buttons, footer)
      send_message(to, message.to_slice, "text", nil, {} of String => String, nodes)
    end

    def send_buttons(to : String, text : String, buttons : Hash(String, String), footer : String? = nil,
                     nodes : Array(WANode) = BUTTON_NODES) : String
      send_buttons(to, text, buttons.map { |id, label| Button.new(id, label) }, footer, nodes)
    end

    def send_list(to : String, title : String, text : String, button : String, sections : Array(ListSection),
                  footer : String? = nil, nodes : Array(WANode) = BUTTON_NODES) : String
      message = Interactive.list(title, text, button, sections, footer)
      send_message(to, message.to_slice, "text", nil, {} of String => String, nodes)
    end

    def send_url_button(to : String, text : String, label : String, url : String,
                        nodes : Array(WANode) = BUTTON_NODES) : String
      message = Interactive.url_button(text, label, url)
      send_message(to, message.to_slice, "text", nil, {} of String => String, nodes)
    end
  end
end
