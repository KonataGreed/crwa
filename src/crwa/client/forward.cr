require "../messages/forward"

module Crwa
  class Client
    def forward(to : String, msg : Message) : String
      if media = msg.media
        caption = msg.text.empty? ? nil : msg.text
        send_media(to, media.download, media.mimetype, caption, media.kind, media.filename, media.voice?, media.gif?, media.animated?)
      else
        send_message(to, Forward.text_message(msg.text))
      end
    end
  end
end
