require "uri"

module Crwa
  record Roll, total : Int32, rolls : Array(Int32), modifier : Int32 do
    def to_s(io : IO) : Nil
      io << total
      io << " (" << rolls.join(" + ")
      io << (modifier < 0 ? " - #{-modifier}" : " + #{modifier}") unless modifier == 0
      io << ")"
    end
  end

  module CR
    def e164(value : String) : String
      digits = phone(value)
      raise ArgumentError.new("invalid phone number: #{value.inspect}") unless valid_phone?(digits)
      "+#{digits}"
    end

    def mask_phone(value : String, visible : Int32 = 4) : String
      digits = phone(value)
      raise ArgumentError.new("invalid phone number: #{value.inspect}") if digits.empty?
      keep = visible.clamp(0, digits.size)
      "+#{"•" * (digits.size - keep)}#{digits[digits.size - keep, keep]}"
    end

    def newsletter?(value : String) : Bool
      value.ends_with?("@newsletter")
    end

    def status?(value : String) : Bool
      value == "status@broadcast"
    end

    def jid_kind(value : String) : Symbol
      return :status if status?(value)
      return :broadcast if broadcast?(value)
      return :newsletter if newsletter?(value)
      return :group if group?(value)
      return :lid if lid?(value)
      return :user if user?(value)
      :unknown
    end

    def valid_jid?(value : String) : Bool
      value.matches?(/\A[\w.\-]+(:\d+)?@(s\.whatsapp\.net|g\.us|lid|broadcast|newsletter)\z/)
    end

    def parse_size(text : String) : Int64?
      match = text.strip.match(/\A(\d+(?:\.\d+)?)\s*(b|kb|mb|gb|tb)?\z/i) || return nil
      power = {"b" => 0, "kb" => 1, "mb" => 2, "gb" => 3, "tb" => 4}[(match[2]? || "b").downcase]
      (match[1].to_f * 1024.0 ** power).to_i64
    end

    def parse_bool(text : String) : Bool?
      case text.strip.downcase
      when "1", "true", "yes", "y", "on", "si", "sí", "s", "sim" then true
      when "0", "false", "no", "n", "off", "nao", "não"          then false
      end
    end

    def levenshtein(a : String, b : String) : Int32
      return b.size if a.empty?
      return a.size if b.empty?
      left = a.chars
      right = b.chars
      previous = (0..right.size).to_a
      left.each_with_index do |ca, i|
        current = [i + 1]
        right.each_with_index do |cb, j|
          cost = ca == cb ? 0 : 1
          current << {previous[j + 1] + 1, current[j] + 1, previous[j] + cost}.min
        end
        previous = current
      end
      previous.last
    end

    def closest(word : String, options : Array(String), max : Int32 = 2) : String?
      target = word.downcase
      best = options.min_by? { |option| levenshtein(target, option.downcase) }
      best if best && levenshtein(target, best.downcase) <= max
    end

    def wrap(text : String, width : Int32 = 40) : String
      raise ArgumentError.new("width must be positive") unless width > 0
      text.lines.map do |line|
        rows = [] of String
        current = ""
        line.split(' ').each do |word|
          word = word.to_s
          while word.size > width
            rows << current unless current.empty?
            rows << word[0, width]
            word = word[width..]
            current = ""
          end
          if current.empty?
            current = word
          elsif current.size + 1 + word.size <= width
            current += " #{word}"
          else
            rows << current
            current = word
          end
        end
        rows << current unless current.empty?
        rows.empty? ? "" : rows.join('\n')
      end.join('\n')
    end

    def table(headers : Array(String), rows : Array(Array(String))) : String
      raise ArgumentError.new("a table needs at least one column") if headers.empty?
      rows.each do |row|
        raise ArgumentError.new("every row needs #{headers.size} cells, got #{row.size}") unless row.size == headers.size
      end
      widths = headers.map_with_index { |head, i| ([head] + rows.map(&.[i])).map(&.size).max }
      line = ->(cells : Array(String)) { cells.map_with_index { |cell, i| cell.ljust(widths[i]) }.join(" | ").rstrip }
      rule = widths.map { |w| "-" * w }.join("-+-")
      mono(([line.call(headers), rule] + rows.map { |row| line.call(row) }).join('\n'))
    end

    def roll(expression : String, random : Random = Random.new) : Roll?
      match = expression.strip.downcase.match(/\A(\d{0,3})d(\d{1,4})\s*(?:([+-])\s*(\d{1,6}))?\z/) || return nil
      count = match[1].empty? ? 1 : match[1].to_i
      sides = match[2].to_i
      return nil unless (1..100).includes?(count) && (2..1000).includes?(sides)
      modifier = match[4]?.try(&.to_i) || 0
      modifier = -modifier if match[3]? == "-"
      rolls = Array.new(count) { random.rand(1..sides) }
      Roll.new(rolls.sum + modifier, rolls, modifier)
    end

    def choose(options : Array(T)) : T? forall T
      options.empty? ? nil : options.sample
    end

    def safe_url?(value : String) : Bool
      uri = URI.parse(value)
      return false unless {"http", "https"}.includes?(uri.scheme)
      host = (uri.host || return false).downcase
      return false if host.empty? || host == "localhost" || host.ends_with?(".localhost") || host.ends_with?(".local")
      return false if host.includes?(':') || host == "0.0.0.0"
      if host.matches?(/\A\d+\.\d+\.\d+\.\d+\z/)
        a, b = host.split('.').first(2).map(&.to_i)
        return false if a == 10 || a == 127 || a == 0 || (a == 169 && b == 254) || (a == 192 && b == 168) || (a == 172 && (16..31).includes?(b))
      end
      true
    rescue
      false
    end
  end
end
