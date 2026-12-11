require "random/secure"
require "./throttle"
require "./helpers"
require "./convert"

module Crwa
  # Helper toolkit, reachable as cr.function (e.g. cr.jid("595..."), cr.bold("hi"))
  module CR
    extend self

    USER_SERVER  = "@s.whatsapp.net"
    GROUP_SERVER = "@g.us"
    LID_SERVER   = "@lid"

    MIME = {
      ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg", ".png" => "image/png", ".webp" => "image/webp",
      ".gif" => "image/gif", ".bmp" => "image/bmp",
      ".mp4" => "video/mp4", ".mov" => "video/quicktime", ".mkv" => "video/x-matroska",
      ".webm" => "video/webm", ".avi" => "video/x-msvideo", ".3gp" => "video/3gpp",
      ".mp3" => "audio/mpeg", ".m4a" => "audio/mp4", ".aac" => "audio/aac", ".wav" => "audio/wav",
      ".flac" => "audio/flac", ".ogg" => "audio/ogg; codecs=opus", ".opus" => "audio/ogg; codecs=opus",
      ".pdf" => "application/pdf", ".zip" => "application/zip", ".json" => "application/json",
      ".txt" => "text/plain", ".csv" => "text/csv", ".html" => "text/html",
      ".doc" => "application/msword",
      ".docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
      ".xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      ".pptx" => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
      ".apk" => "application/vnd.android.package-archive",
    }

    EXTENSIONS = {
      "image/jpeg" => "jpg", "image/png" => "png", "image/webp" => "webp", "image/gif" => "gif",
      "video/mp4" => "mp4", "video/quicktime" => "mov", "video/x-matroska" => "mkv", "video/webm" => "webm",
      "audio/mpeg" => "mp3", "audio/mp4" => "m4a", "audio/aac" => "aac", "audio/ogg" => "ogg",
      "audio/wav" => "wav", "application/pdf" => "pdf", "application/zip" => "zip",
      "application/json" => "json", "text/plain" => "txt", "text/csv" => "csv",
    }

    # JIDs

    # Phone number or JID to a full JID. Numbers become user JIDs
    def jid(value : String) : String
      return value if value.includes?('@')
      digits = value.gsub(/\D/, "")
      raise ArgumentError.new("invalid phone number: #{value.inspect}") if digits.empty?
      "#{digits}#{USER_SERVER}"
    end

    def jids(values : Array(String)) : Array(String)
      values.map { |value| jid(value) }
    end

    def user(value : String) : String
      value.split(/[:@]/).first? || ""
    end

    def device(value : String) : Int32
      value.match(/:(\d+)@/).try(&.[1].to_i) || 0
    end

    # JID without the device part
    def bare(value : String) : String
      value.sub(/:\d+@/, "@")
    end

    def phone(value : String) : String
      user(value).gsub(/\D/, "")
    end

    def user?(value : String) : Bool
      value.ends_with?(USER_SERVER)
    end

    def group?(value : String) : Bool
      value.ends_with?(GROUP_SERVER)
    end

    def lid?(value : String) : Bool
      value.ends_with?(LID_SERVER)
    end

    def broadcast?(value : String) : Bool
      value.ends_with?("@broadcast")
    end

    def same_user?(a : String, b : String) : Bool
      user(a) == user(b)
    end

    def valid_phone?(value : String) : Bool
      (8..15).includes?(value.gsub(/\D/, "").size)
    end

    # Text

    def mention(value : String) : String
      "@#{user(value)}"
    end

    # JIDs of every @number found in a text
    def mentioned_jids(text : String) : Array(String)
      list = [] of String
      text.scan(/@(\d{5,20})/) { |m| list << "#{m[1]}#{USER_SERVER}" }
      list.uniq
    end

    def bold(text : String) : String
      "*#{text}*"
    end

    def italic(text : String) : String
      "_#{text}_"
    end

    def strike(text : String) : String
      "~#{text}~"
    end

    def mono(text : String) : String
      "```#{text}```"
    end

    def code(text : String) : String
      "`#{text}`"
    end

    def quote(text : String) : String
      text.lines.map { |line| "> #{line}" }.join('\n')
    end

    def bullets(items : Array(String), mark : String = "•") : String
      items.map { |item| "#{mark} #{item}" }.join('\n')
    end

    def numbered(items : Array(String)) : String
      items.map_with_index(1) { |item, i| "#{i}. #{item}" }.join('\n')
    end

    # "*key*: value" lines
    def pairs(data : Hash(String, String)) : String
      data.map { |key, value| "#{bold(key)}: #{value}" }.join('\n')
    end

    def truncate(text : String, size : Int32, tail : String = "...") : String
      return text if text.size <= size
      text[0, Math.max(size - tail.size, 0)] + tail
    end

    # Splits long text into parts of at most size characters, cutting at line breaks or spaces
    def chunk(text : String, size : Int32 = 4000) : Array(String)
      raise ArgumentError.new("size must be positive") unless size > 0
      parts = [] of String
      return parts if text.empty?
      rest = text
      while rest.size > size
        cut = rest.rindex('\n', size) || rest.rindex(' ', size) || size
        cut = size if cut == 0
        parts << rest[0, cut].rstrip
        rest = rest[cut..].lstrip
      end
      parts << rest unless rest.empty?
      parts
    end

    def urls(text : String) : Array(String)
      list = [] of String
      text.scan(%r{https?://[^\s]+}) { |m| list << m[0].rstrip(".,;:!?)") }
      list
    end

    # Commands

    # Splits arguments by spaces, keeping "quoted text" together
    def split_args(text : String) : Array(String)
      args = [] of String
      text.scan(/"([^"]*)"|(\S+)/) { |m| args << (m[1]? || m[2]) }
      args
    end

    # "!Name a "b c"" => {"name", ["a", "b c"]}, nil when text is not a command
    def parse_command(text : String, prefix : String = "!") : {String, Array(String)}?
      return nil unless text.starts_with?(prefix)
      parts = split_args(text.lchop(prefix).strip)
      name = parts.shift? || return nil
      {name.downcase, parts}
    end

    # Numbers and time

    def human_size(bytes : Int) : String
      units = ["B", "KB", "MB", "GB", "TB"]
      value = bytes.to_f
      i = 0
      while value >= 1024 && i < units.size - 1
        value /= 1024
        i += 1
      end
      i == 0 ? "#{bytes} B" : "#{value.round(1)} #{units[i]}"
    end

    def human_duration(span : Time::Span) : String
      total = span.total_seconds.to_i
      return "0s" if total <= 0
      days, rest = total.divmod(86400)
      hours, rest = rest.divmod(3600)
      minutes, seconds = rest.divmod(60)
      parts = [] of String
      parts << "#{days}d" if days > 0
      parts << "#{hours}h" if hours > 0
      parts << "#{minutes}m" if minutes > 0
      parts << "#{seconds}s" if seconds > 0
      parts.join(' ')
    end

    def ago(time : Time) : String
      "#{human_duration(Time.utc - time)} ago"
    end

    def stamp(time : Time = Time.utc, format : String = "%Y-%m-%d %H:%M:%S") : String
      time.to_s(format)
    end

    # Files

    def mime_for(path : String, default : String = "application/octet-stream") : String
      MIME.fetch(File.extname(path).downcase, default)
    end

    def extension_for(mime : String) : String
      base = mime.split(';')[0].strip.downcase
      EXTENSIONS[base]? || base.split('/')[1]? || "bin"
    end

    # Strips directories and odd characters from a name that came from another person
    def safe_filename(name : String, fallback : String = "file") : String
      base = File.basename(name.gsub('\\', '/'))
      clean = base.gsub(/[^\w.\- ]/, "_").lstrip('.').strip
      clean.empty? ? fallback : clean
    end

    # Flow

    # Block result, or default when it raises
    def safe(default = nil)
      yield
    rescue
      default
    end

    # Runs the block until it succeeds, waiting longer after each failure
    def with_retry(times : Int32 = 3, delay : Time::Span = 1.second)
      attempt = 0
      loop do
        attempt += 1
        begin
          return yield
        rescue ex
          raise ex if attempt >= times
          sleep delay * attempt
        end
      end
    end

    # Random human-like pause
    def pause(min : Float64 = 0.5, max : Float64 = 1.5) : Nil
      sleep((min + Random.rand * (max - min)).seconds)
    end

    # How long a person would take to type the text
    def typing_time(text : String, chars_per_second : Float64 = 25.0) : Time::Span
      (text.size / chars_per_second).clamp(0.8, 6.0).seconds
    end

    def message_id : String
      "3EB0" + Random::Secure.hex(9).upcase
    end

    def cooldown(span : Time::Span = 5.seconds) : Cooldown
      Cooldown.new(span)
    end

    def throttle(gap : Time::Span = 1.second) : Throttle
      Throttle.new(gap)
    end
  end
end

def cr
  Crwa::CR
end
