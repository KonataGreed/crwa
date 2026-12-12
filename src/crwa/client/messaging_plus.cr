module Crwa
  class Client
    def unreact(msg : Message) : String
      react(msg, "")
    end

    def mark_played(msg : Message)
      attrs = {"id" => msg.id, "to" => msg.chat, "type" => "played", "t" => Time.utc.to_unix.to_s}
      attrs["participant"] = msg.sender if msg.group?
      send_node(WANode.new("receipt", attrs))
    end

    def recording(chat : String, duration : Time::Span = 2.seconds) : Nil
      send_chat_state(chat, "composing", true)
      sleep duration
      send_chat_state(chat, "paused")
    end

    def stop_typing(chat : String)
      send_chat_state(chat, "paused")
    end

    def send_text_expiring(to : String, text : String, seconds : Int32) : String
      send_message(to, Rich.expiring_text(text, seconds))
    end

    def send_forwarded_text(to : String, text : String, score : Int32 = 1) : String
      send_message(to, Rich.forwarded_text(text, score))
    end

    def send_code(to : String, text : String, code : String, label : String = "Copy code") : String
      send_native(to, text, [Native.copy(label, code)])
    end

    def send_table(to : String, headers : Array(String), rows : Array(Array(String))) : String
      send_text(to, CR.table(headers, rows))
    end

    def send_image_url(to : String, url : String, caption : String? = nil) : String
      file = Fetch.get(url)
      send_media_ex(to, file.data, url_mime(file, "image/", "image/jpeg"), :image, caption)
    end

    def send_video_url(to : String, url : String, caption : String? = nil) : String
      file = Fetch.get(url)
      send_media_ex(to, file.data, url_mime(file, "video/", "video/mp4"), :video, caption)
    end

    def send_audio_url(to : String, url : String) : String
      file = Fetch.get(url)
      send_media_ex(to, file.data, url_mime(file, "audio/", "audio/mpeg"), :audio)
    end

    def send_document_url(to : String, url : String, caption : String? = nil, filename : String? = nil) : String
      file = Fetch.get(url)
      mime = file.mime || CR.mime_for(file.name)
      send_media_ex(to, file.data, mime, :document, caption, filename || file.name)
    end

    def send_sticker_url(to : String, url : String) : String
      file = Fetch.get(url, 2_i64 * 1024 * 1024)
      send_media_ex(to, file.data, "image/webp", :sticker, nil, nil, false, false, animated_webp?(file.data))
    end

    private def url_mime(file : Fetch::Result, prefix : String, fallback : String) : String
      mime = file.mime
      return mime if mime && mime.starts_with?(prefix)
      guessed = CR.mime_for(file.name, fallback)
      guessed.starts_with?(prefix) ? guessed : fallback
    end
  end
end
