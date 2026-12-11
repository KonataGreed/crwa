require "json"
require "random/secure"

module Crwa
  module CR
    STICKER_FILTER = "scale=512:512:force_original_aspect_ratio=decrease,fps=15,format=rgba,pad=512:512:-1:-1:color=0x00000000"

    # Runs ffmpeg and raises with its last error line when it fails. Termux: pkg install ffmpeg
    def ffmpeg(args : Array(String)) : Nil
      err = IO::Memory.new
      status = Process.run("ffmpeg", ["-y", "-nostdin", "-loglevel", "error"] + args, error: err)
      return if status.success?
      raise "ffmpeg failed: #{err.to_s.strip.lines.last? || status.exit_code}"
    rescue IO::Error
      raise "ffmpeg not found, install it first (Termux: pkg install ffmpeg)"
    end

    # Image, GIF or video to a 512x512 WebP sticker. Videos are cut to the first seconds
    def to_sticker(input : String, target : String, seconds : Int32 = 8) : String
      raise ArgumentError.new("file not found: #{input}") unless File.exists?(input)
      ffmpeg(["-i", input, "-t", seconds.to_s, "-vf", STICKER_FILTER, "-c:v", "libwebp",
              "-loop", "0", "-an", "-q:v", "50", target])
      target
    end

    # Any audio or video to an Ogg/Opus voice note. seconds cuts it to that length
    def to_voice(input : String, target : String, seconds : Int32? = nil) : String
      raise ArgumentError.new("file not found: #{input}") unless File.exists?(input)
      limit = seconds ? ["-t", seconds.to_s] : [] of String
      ffmpeg(["-i", input] + limit + ["-vn", "-c:a", "libopus", "-b:a", "24k", "-ar", "48000", "-ac", "1", "-f", "ogg", target])
      target
    end

    # Length in whole seconds of an Ogg/Opus file, 0 when it cannot be read
    def ogg_seconds(data : Bytes) : Int32
      index = data.size - 14
      while index >= 0
        if data[index] == 0x4F_u8 && data[index + 1] == 0x67_u8 && data[index + 2] == 0x67_u8 && data[index + 3] == 0x53_u8
          granule = IO::ByteFormat::LittleEndian.decode(UInt64, data[index + 6, 8])
          return 0 if granule == 0 || granule > 100_000_000_000_u64
          samples = granule > 312 ? granule - 312 : granule
          return Math.max(((samples + 24000) // 48000).to_i, 1)
        end
        index -= 1
      end
      0
    end

    # Adds the pack name and author that WhatsApp shows for a sticker (EXIF chunk in the WebP).
    # Returns the data unchanged when it is not a WebP it understands
    def sticker_exif(webp : Bytes, pack : String, author : String) : Bytes
      return webp if webp.size < 20 || String.new(webp[0, 4]) != "RIFF" || String.new(webp[8, 4]) != "WEBP"

      json = JSON.build do |j|
        j.object do
          j.field "sticker-pack-id", "crwa.#{Random::Secure.hex(8)}"
          j.field "sticker-pack-name", pack
          j.field "sticker-pack-publisher", author
          j.field "emojis", ["♡"]
        end
      end
      text = json.to_slice
      header = Bytes[0x49_u8, 0x49_u8, 0x2A_u8, 0x00_u8, 0x08_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x01_u8, 0x00_u8,
                     0x41_u8, 0x57_u8, 0x07_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x00_u8, 0x16_u8, 0x00_u8,
                     0x00_u8, 0x00_u8]
      IO::ByteFormat::LittleEndian.encode(text.size.to_u32, header[14, 4])
      exif = header + text

      chunk = IO::Memory.new
      chunk.write("EXIF".to_slice)
      chunk.write_bytes(exif.size.to_u32, IO::ByteFormat::LittleEndian)
      chunk.write(exif)
      chunk.write_byte(0_u8) if exif.size.odd?

      body = Bytes.new(webp.size - 12)
      body.copy_from(webp[12, webp.size - 12])
      return webp if body.size < 8
      kind = String.new(body[0, 4])
      size = IO::ByteFormat::LittleEndian.decode(UInt32, body[4, 4]).to_i

      inner = IO::Memory.new
      case kind
      when "VP8X"
        return webp if body.size < 18
        body[8] = body[8] | 0x08_u8
        inner.write(body)
      when "VP8 ", "VP8L"
        return webp if 8 + size > body.size
        width, height = webp_dims(kind, body[8, size])
        flags = kind == "VP8L" ? 0x18_u8 : 0x08_u8
        inner.write("VP8X".to_slice)
        inner.write(Bytes[0x0A_u8, 0x00_u8, 0x00_u8, 0x00_u8, flags, 0x00_u8, 0x00_u8, 0x00_u8])
        inner.write(le24(width - 1))
        inner.write(le24(height - 1))
        inner.write(body)
      else
        return webp
      end
      inner.write(chunk.to_slice)

      result = IO::Memory.new
      result.write("RIFF".to_slice)
      result.write_bytes((inner.size + 4).to_u32, IO::ByteFormat::LittleEndian)
      result.write("WEBP".to_slice)
      result.write(inner.to_slice)
      result.to_slice
    end

    private def webp_dims(kind : String, data : Bytes) : {Int32, Int32}
      if kind == "VP8L" && data.size >= 5 && data[0] == 0x2F_u8
        bits = IO::ByteFormat::LittleEndian.decode(UInt32, data[1, 4])
        return {((bits & 0x3FFF_u32) + 1).to_i, (((bits >> 14) & 0x3FFF_u32) + 1).to_i}
      elsif kind == "VP8 " && data.size >= 10
        width = IO::ByteFormat::LittleEndian.decode(UInt16, data[6, 2]) & 0x3FFF_u16
        height = IO::ByteFormat::LittleEndian.decode(UInt16, data[8, 2]) & 0x3FFF_u16
        return {width.to_i, height.to_i}
      end
      {512, 512}
    end

    private def le24(value : Int32) : Bytes
      Bytes[(value & 0xFF).to_u8, ((value >> 8) & 0xFF).to_u8, ((value >> 16) & 0xFF).to_u8]
    end
  end
end
