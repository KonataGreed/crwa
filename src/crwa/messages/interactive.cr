require "json"
require "../proto/pb"
require "../proto/arm"

module Crwa
  record Button, id : String, text : String
  record ListRow, id : String, title : String, description : String = ""
  record ListSection, title : String, rows : Array(ListRow)

  module Interactive
    MAX_BUTTONS = 3
    MAX_ROWS    = 10

    # Modern buttons: interactiveMessage (45) with nativeFlowMessage quick_reply.
    # The legacy buttonsMessage (42) is no longer rendered by most accounts.
    def self.buttons(text : String, buttons : Array(Button), footer : String? = nil) : Pb
      raise ArgumentError.new("buttons need a body text") if text.empty?
      raise ArgumentError.new("use 1 to #{MAX_BUTTONS} buttons") unless (1..MAX_BUTTONS).includes?(buttons.size)
      raise ArgumentError.new("button ids must be unique") unless buttons.map(&.id).uniq.size == buttons.size
      raise ArgumentError.new("buttons need an id and a label") if buttons.any? { |b| b.id.empty? || b.text.empty? }

      native = Pb.new
      buttons.each do |button|
        params = {"display_text" => button.text, "id" => button.id}.to_json
        native.msg(1, Pb.new.str(1, "quick_reply").str(2, params))
      end

      body = Pb.new.msg(2, Pb.new.str(1, text))
      footer.try { |line| body.msg(3, Pb.new.str(1, line)) }
      body.msg(6, native)
      Pb.new.msg(45, body)
    end

    def self.list(title : String, text : String, button : String, sections : Array(ListSection), footer : String? = nil) : Pb
      raise ArgumentError.new("a list needs at least one section") if sections.empty?
      raise ArgumentError.new("every section needs at least one row") if sections.any? { |s| s.rows.empty? }
      total = sections.sum { |s| s.rows.size }
      raise ArgumentError.new("a list takes at most #{MAX_ROWS} rows, got #{total}") if total > MAX_ROWS

      body = Pb.new.str(1, title).str(2, text).str(3, button).int(4, 1)
      sections.each do |section|
        group = Pb.new.str(1, section.title)
        section.rows.each do |row|
          item = Pb.new.str(1, row.title)
          item.str(2, row.description) unless row.description.empty?
          group.msg(2, item.str(3, row.id))
        end
        body.msg(5, group)
      end
      footer.try { |line| body.str(7, line) }
      Pb.new.msg(36, body)
    end

    # Returns {button_id, text} when the message is a reply to a button or list.
    def self.reply(fields : Hash(Int32, Bytes)) : {String, String}?
      # Button reply (buttonsResponseMessage) arrives at field 29 in this WhatsApp version
      if raw = fields[29]?
        data = Arm.decode(raw)
        if id = text_of(data, 1)
          return {id, text_of(data, 2) || id}
        end
      end

      # Modern button reply: interactiveResponseMessage (48).
      # The id is inside a JSON string ({"id":"..."}); search for it instead of
      # relying on the exact nesting of the protobuf fields.
      if raw = fields[48]?
        if id = find_id(raw)
          return {id, id}
        end
      end

      # Legacy button reply: buttonsResponseMessage (43)
      if raw = fields[43]?
        data = Arm.decode(raw)
        id = text_of(data, 1) || return nil
        return {id, text_of(data, 2) || id}
      end

      # List reply: listResponseMessage (39)
      if raw = fields[39]?
        data = Arm.decode(raw)
        row = data[3]? || return nil
        id = text_of(Arm.decode(row), 1) || return nil
        return {id, text_of(data, 1) || id}
      end
      nil
    rescue
      nil
    end

    # Looks for "id":"..." in a message, descending into nested fields.
    private def self.find_id(data : Bytes, depth : Int32 = 0) : String?
      return nil if depth > 5
      if m = String.new(data).scrub.match(/"id"\s*:\s*"([^"]+)"/)
        return m[1]
      end
      Arm.decode(data).each_value do |value|
        if found = find_id(value, depth + 1)
          return found
        end
      end
      nil
    rescue
      nil
    end

    private def self.text_of(data : Hash(Int32, Bytes), field : Int32) : String?
      data[field]?.try { |bytes| String.new(bytes) }
    end
  end
end
