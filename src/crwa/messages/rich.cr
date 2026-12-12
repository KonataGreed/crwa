require "../proto/arm"
require "../proto/builder"
require "../proto/pb"

module Crwa
  record MessageKey, chat : String, id : String, from_me : Bool, participant : String?

  module Rich
    PIN_DAY   =    86_400
    PIN_WEEK  =   604_800
    PIN_MONTH = 2_592_000

    record Protocol, kind : Symbol, key : MessageKey, text : String

    def self.view_once(inner : Bytes) : Bytes
      wrap = ArmBuilder.new
      wrap.message_field(1, inner)
      msg = ArmBuilder.new
      msg.message_field(37, wrap.to_slice)
      msg.to_slice
    end

    def self.link_preview(text : String, url : String, title : String, description : String = "",
                          thumbnail : Bytes? = nil, context : Bytes? = nil) : Bytes
      raise ArgumentError.new("text is empty") if text.empty?
      raise ArgumentError.new("url is empty") if url.empty?
      ext = ArmBuilder.new
      ext.string_field(1, text)
      ext.string_field(2, url)
      ext.string_field(4, url)
      ext.string_field(5, description) unless description.empty?
      ext.string_field(6, title)
      thumbnail.try { |t| ext.bytes_field(16, t) }
      context.try { |c| ext.message_field(17, c) }
      msg = ArmBuilder.new
      msg.message_field(6, ext.to_slice)
      msg.to_slice
    end

    def self.pin(key : Bytes, pin : Bool = true, duration : Int32 = PIN_WEEK,
                 now : Int64 = Time.utc.to_unix_ms) : Bytes
      raise ArgumentError.new("duration must be positive") if pin && duration <= 0
      body = ArmBuilder.new
      body.message_field(1, key)
      body.varint_field(2, pin ? 1 : 2)
      body.varint_field(3, now)
      info = ArmBuilder.new
      info.varint_field(5, pin ? duration : 0)
      msg = ArmBuilder.new
      msg.message_field(35, info.to_slice)
      msg.message_field(63, body.to_slice)
      msg.to_slice
    end

    def self.expiring_text(text : String, seconds : Int32) : Bytes
      raise ArgumentError.new("text is empty") if text.empty?
      raise ArgumentError.new("seconds must be positive") unless seconds > 0
      ctx = ArmBuilder.new
      ctx.varint_field(25, seconds)
      with_context(text, ctx)
    end

    def self.forwarded_text(text : String, score : Int32 = 1) : Bytes
      raise ArgumentError.new("text is empty") if text.empty?
      raise ArgumentError.new("score must be between 1 and 127") unless (1..127).includes?(score)
      ctx = ArmBuilder.new
      ctx.varint_field(21, score)
      ctx.bool_field(22, true)
      with_context(text, ctx)
    end

    private def self.with_context(text : String, ctx : ArmBuilder) : Bytes
      ext = ArmBuilder.new
      ext.string_field(1, text)
      ext.message_field(17, ctx.to_slice)
      msg = ArmBuilder.new
      msg.message_field(6, ext.to_slice)
      msg.to_slice
    end

    def self.argb(color : String) : UInt32
      hex = color.lstrip('#')
      raise ArgumentError.new("color must be #RRGGBB, got #{color.inspect}") unless hex.matches?(/\A[0-9a-fA-F]{6}\z/)
      0xFF000000_u32 | hex.to_u32(16)
    end

    def self.status_text(text : String, background : UInt32? = nil, font : Int32 = 0) : Bytes
      raise ArgumentError.new("text is empty") if text.empty?
      ext = Pb.new.str(1, text)
      background.try { |argb| ext.fixed32(7, 0xFFFFFFFF_u32).fixed32(8, argb) }
      ext.int(9, font) if font > 0
      Pb.new.msg(6, ext).to_slice
    end

    def self.vcard(name : String, phone : String) : String
      digits = phone.gsub(/\D/, "")
      raise ArgumentError.new("invalid phone number: #{phone.inspect}") if digits.empty?
      "BEGIN:VCARD\nVERSION:3.0\nFN:#{name}\nTEL;type=CELL;waid=#{digits}:+#{digits}\nEND:VCARD"
    end

    def self.contacts(display : String, people : Array(Tuple(String, String))) : Bytes
      raise ArgumentError.new("contacts needs at least one person") if people.empty?
      list = ArmBuilder.new
      list.string_field(1, display)
      people.each do |name, phone|
        c = ArmBuilder.new
        c.string_field(1, name)
        c.string_field(16, vcard(name, phone))
        list.message_field(2, c.to_slice)
      end
      msg = ArmBuilder.new
      msg.message_field(13, list.to_slice)
      msg.to_slice
    end

    def self.group_invite(group : String, code : String, name : String, caption : String? = nil,
                          expires : Int64 = 0_i64) : Bytes
      raise ArgumentError.new("group must be a group jid") unless group.ends_with?("@g.us")
      raise ArgumentError.new("invite code is empty") if code.empty?
      inv = ArmBuilder.new
      inv.string_field(1, group)
      inv.string_field(2, code)
      inv.varint_field(3, expires) if expires > 0
      inv.string_field(4, name)
      caption.try { |c| inv.string_field(6, c) }
      msg = ArmBuilder.new
      msg.message_field(28, inv.to_slice)
      msg.to_slice
    end

    def self.read_key(raw : Bytes) : MessageKey
      f = Arm.fields(raw)
      MessageKey.new(str(f, 1), str(f, 3), Arm.uint(f, 2) == 1_u64, f[4]?.try(&.as?(Bytes)).try { |b| String.new(b) })
    end

    def self.reaction(raw : Bytes) : {MessageKey, String}?
      f = Arm.fields(raw)
      key = f[1]?.try(&.as?(Bytes)) || return nil
      {read_key(key), str(f, 2)}
    end

    def self.protocol(raw : Bytes) : Protocol?
      f = Arm.fields(raw)
      key_raw = f[1]?.try(&.as?(Bytes)) || return nil
      key = read_key(key_raw)
      case Arm.uint(f, 2)
      when 0_u64
        Protocol.new(:revoke, key, "")
      when 14_u64
        edited = f[14]?.try(&.as?(Bytes)) || return nil
        inner = Arm.fields(edited)
        body = str(inner, 1)
        if body.empty? && (ext = inner[6]?.try(&.as?(Bytes)))
          body = str(Arm.fields(ext), 1)
        end
        Protocol.new(:edit, key, body)
      end
    end

    private def self.str(f : Hash(Int32, Bytes | UInt64), n : Int32) : String
      f[n]?.try(&.as?(Bytes)).try { |b| String.new(b) } || ""
    end
  end
end
