module Crwa
  class Client
    # Same as send_media with the type first. Kept for older code
    def send_media_ex(to : String, data : Bytes, mimetype : String, kind : Symbol? = nil,
                      caption : String? = nil, filename : String? = nil,
                      voice : Bool = false, gif : Bool = false, animated : Bool = false) : String
      send_media(to, data, mimetype, caption, kind, filename, voice, gif, animated)
    end

    def send_gif(to : String, path : String, caption : String? = nil) : String
      send_file(to, path, caption, :video, gif: true)
    end

    # Ogg/Opus file sent as a voice note
    def send_voice(to : String, path : String) : String
      send_media(to, read_bytes(path), "audio/ogg; codecs=opus", nil, :audio, voice: true)
    end

    # WebP sticker; animated ones are detected automatically
    def send_sticker(to : String, path : String) : String
      data = read_bytes(path)
      send_media(to, data, "image/webp", nil, :sticker, animated: animated_webp?(data))
    end

    # Animated WebP files contain an "ANIM" chunk near the header
    private def animated_webp?(data : Bytes) : Bool
      head = data[0, Math.min(data.size, 80)]
      return false if head.size < 4
      (0...(head.size - 3)).any? do |i|
        head[i] == 0x41 && head[i + 1] == 0x4E && head[i + 2] == 0x49 && head[i + 3] == 0x4D
      end
    end
  end
end
