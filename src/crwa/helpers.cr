module Crwa
  module CR
    # "1h30m", "2d", "90s" or just "45" (seconds) to a time span. nil when the text is not a duration
    def parse_duration(text : String) : Time::Span?
      clean = text.strip.downcase
      return clean.to_i.seconds if clean.matches?(/\A\d{1,9}\z/)
      return nil unless clean.matches?(/\A(\d{1,9}[dhms])+\z/)
      total = 0_i64
      clean.scan(/(\d{1,9})([dhms])/) do |m|
        amount = m[1].to_i64
        total += case m[2]
                 when "d" then amount * 86400
                 when "h" then amount * 3600
                 when "m" then amount * 60
                 else          amount
                 end
      end
      total.seconds
    end

    # 1234567 => "1,234,567"
    def with_commas(value : Int) : String
      grouped = value.abs.to_s.reverse.scan(/\d{1,3}/).map(&.[0]).join(',').reverse
      value < 0 ? "-#{grouped}" : grouped
    end

    # plural(1, "file") => "1 file", plural(3, "file") => "3 files"
    def plural(count : Int, one : String, many : String = "#{one}s") : String
      "#{count} #{count == 1 ? one : many}"
    end

    # progress_bar(0.5, 10) => "[#####-----] 50%"
    def progress_bar(fraction : Float64, width : Int32 = 10) : String
      raise ArgumentError.new("width must be positive") unless width > 0
      ratio = fraction.nan? ? 0.0 : fraction.clamp(0.0, 1.0)
      filled = (ratio * width).round.to_i
      bar = "#" * filled + "-" * (width - filled)
      "[#{bar}] #{(ratio * 100).round.to_i}%"
    end

    # Removes WhatsApp marks (*bold*, _italic_, ~strike~, `code`, ```mono```) and keeps the text
    def strip_format(text : String) : String
      text.gsub(/```([^`]*)```/, "\\1").gsub(/(?<!\w)([*_~`])([^\s*_~`](?:[^*_~`\n]*[^\s*_~`])?)\1(?!\w)/, "\\2")
    end
  end
end
