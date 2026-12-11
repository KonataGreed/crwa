require "./pb"
require "./arm/arm"

module Crwa
  record Button, id : String, text : String
  record ListRow, id : String, title : String, description : String = ""
  record ListSection, title : String, rows : Array(ListRow)

  # Builders for button and list messages, plus the parser for the taps coming back.
  # They only deal with protobuf, so they can be tested without a connection.
  module Interactive
    MAX_BUTTONS = 3
    MAX_ROWS    = 10

    def self.buttons(text : String, buttons : Array(Button), footer : String? = nil) : Pb
      raise ArgumentError.new("buttons need a body text") if text.empty?
      raise ArgumentError.new("use 1 to #{MAX_BUTTONS} buttons") unless (1..MAX_BUTTONS).includes?(buttons.size)
      raise ArgumentError.new("button ids must be unique") unless buttons.map(&.id).uniq.size == buttons.size
      raise ArgumentError.new("buttons need an id and a label") if buttons.any? { |b| b.id.empty? || b.text.empty? }

      body = Pb.new.str(6, text)
      footer.try { |line| body.str(7, line) }
      buttons.each do |button|
        label = Pb.new.str(1, button.text)
        body.msg(9, Pb.new.str(1, button.id).msg(2, label).int(3, 1))
      end
      body.int(10, 1)
      Pb.new.msg(42, body)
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

    # {id, label} when the message is a tap on a button or a list row, nil otherwise
    def self.reply(fields : Hash(Int32, Bytes)) : {String, String}?
      if raw = fields[43]?
        data = Arm.decode(raw)
        id = text_of(data, 1) || return nil
        return {id, text_of(data, 2) || id}
      end
      if raw = fields[39]?
        data = Arm.decode(raw)
        row = data[3]? || return nil
        id = text_of(Arm.decode(row), 1) || return nil
        return {id, text_of(data, 1) || id}
      end
      nil
    end

    private def self.text_of(data : Hash(Int32, Bytes), field : Int32) : String?
      data[field]?.try { |bytes| String.new(bytes) }
    end
  end
end
