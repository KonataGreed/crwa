module Crwa
  class Client
    # Any image, GIF or video: converts it to a WebP sticker (needs ffmpeg) and sends it
    def send_sticker_from(to : String, path : String) : String
      target = File.tempname("crwa_sticker", ".webp")
      begin
        CR.to_sticker(path, target)
        send_sticker(to, target)
      ensure
        File.delete(target) if File.exists?(target)
      end
    end

    # Any audio or video: converts it to an Ogg/Opus voice note (needs ffmpeg) and sends it
    def send_voice_from(to : String, path : String) : String
      target = File.tempname("crwa_voice", ".ogg")
      begin
        CR.to_voice(path, target)
        send_voice(to, target)
      ensure
        File.delete(target) if File.exists?(target)
      end
    end

    # WhatsApp has no sticker that carries sound. This sends the sticker and then a voice note
    # right after it, so they arrive together. Both files can be in any format ffmpeg reads
    def send_sticker_with_voice(to : String, sticker : String, audio : String,
                                gap : Time::Span = 700.milliseconds) : {String, String}
      sticker_id = File.extname(sticker).downcase == ".webp" ? send_sticker(to, sticker) : send_sticker_from(to, sticker)
      sleep gap
      voice_id = [".ogg", ".opus"].includes?(File.extname(audio).downcase) ? send_voice(to, audio) : send_voice_from(to, audio)
      {sticker_id, voice_id}
    end

    # Real WhatsApp sound sticker: the sticker plays a short clip when tapped.
    # sticker and audio can be any file ffmpeg reads (a .webp sticker is sent as it is).
    # pack and author are the names WhatsApp shows for the sticker. max_seconds cuts the audio.
    # dual also includes the plain sticker for clients that do not know sound stickers
    def send_sound_sticker(to : String, sticker : String, audio : String, max_seconds : Int32 = 10,
                           pack : String? = nil, author : String? = nil, dual : Bool = true) : String
      raise ArgumentError.new("max_seconds must be positive") unless max_seconds > 0
      temps = [] of String
      begin
        image = sticker
        unless File.extname(sticker).downcase == ".webp"
          image = File.tempname("crwa_sticker", ".webp")
          temps << image
          CR.to_sticker(sticker, image)
        end
        clip = File.tempname("crwa_sound", ".ogg")
        temps << clip
        CR.to_voice(audio, clip, max_seconds)

        webp = read_bytes(image)
        webp = CR.sticker_exif(webp, pack || "", author || "") if pack || author
        send_sound_sticker_data(to, webp, read_bytes(clip), dual)
      ensure
        temps.each { |path| File.delete(path) if File.exists?(path) }
      end
    end

    # Same with bytes already in memory: a WebP sticker and an Ogg/Opus clip
    def send_sound_sticker_data(to : String, webp : Bytes, ogg : Bytes, dual : Bool = true) : String
      seconds = CR.ogg_seconds(ogg)
      raise ArgumentError.new("the audio is not a valid Ogg/Opus file") if seconds < 1
      animated = animated_webp?(webp)
      image = upload(:sticker, webp)
      sound = upload(:audio, ogg)
      begin
        send_message(to, SoundSticker.message(image, sound, seconds, animated, dual), "media", "sticker")
      rescue ex
        Trace.warn "sound sticker failed (dual=#{dual}): #{ex.message}; trying dual=#{!dual}"
        send_message(to, SoundSticker.message(image, sound, seconds, animated, !dual), "media", "sticker")
      end
    end
  end

  # Builds the protobuf of a WhatsApp sound sticker.
  # Message.audioStickerMessage (134) wraps a Message whose stickerMessage (26) carries the
  # AudioMessage in its field 26. With dual the same sticker without audio goes in stickerMessage (26)
  module SoundSticker
    def self.message(image : Uploaded, sound : Uploaded, seconds : Int32, animated : Bool, dual : Bool = true) : Bytes
      clip = ArmBuilder.new
      clip.string_field(1, sound.url)
      clip.string_field(2, "audio/ogg; codecs=opus")
      clip.bytes_field(3, sound.sha)
      clip.varint_field(4, sound.length)
      clip.varint_field(5, seconds)
      clip.bool_field(6, false)
      clip.bytes_field(7, sound.key)
      clip.bytes_field(8, sound.enc_sha)
      clip.string_field(9, sound.path)
      clip.varint_field(10, Time.utc.to_unix)

      inner = ArmBuilder.new
      inner.message_field(26, sticker(image, animated, clip.to_slice))
      wrapper = ArmBuilder.new
      wrapper.message_field(1, inner.to_slice)

      message = ArmBuilder.new
      message.message_field(26, sticker(image, animated)) if dual
      message.message_field(134, wrapper.to_slice)
      message.to_slice
    end

    def self.sticker(image : Uploaded, animated : Bool, audio : Bytes? = nil) : Bytes
      body = ArmBuilder.new
      body.string_field(1, image.url)
      body.bytes_field(2, image.sha)
      body.bytes_field(3, image.enc_sha)
      body.bytes_field(4, image.key)
      body.string_field(5, "image/webp")
      body.varint_field(6, 512)
      body.varint_field(7, 512)
      body.string_field(8, image.path)
      body.varint_field(9, image.length)
      body.bool_field(13, animated)
      audio.try { |clip| body.message_field(26, clip) }
      body.to_slice
    end
  end
end
