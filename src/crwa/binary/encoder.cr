require "./tokens"

module Crwa
  LIST_EMPTY  =   0
  DICT0       = 236
  LIST8       = 248
  LIST16      = 249
  BINARY8     = 252
  BINARY20    = 253
  BINARY32    = 254
  NIBBLE8     = 255
  HEX8        = 251

  class WANode
    property tag : String
    property attrs : Hash(String, String)
    property content : Bytes | Array(WANode) | String | Nil

    def initialize(@tag, @attrs = {} of String => String, @content = nil)
    end
  end

  class Encoder
    def initialize
      @buf = IO::Memory.new
      @buf.write_byte(0_u8)
    end

    def to_slice : Bytes
      @buf.to_slice
    end

    private def push_byte(b : Int) : Nil
      @buf.write_byte((b & 0xFF).to_u8)
    end

    private def push_bytes(b : Bytes) : Nil
      @buf.write(b)
    end

    private def push_int_n(value : Int32, n : Int32) : Nil
      (n - 1).downto(0) { |i| push_byte((value >> (i * 8)) & 0xFF) }
    end

    private def push_int8(v : Int32); push_int_n(v, 1); end
    private def push_int16(v : Int32); push_int_n(v, 2); end
    private def push_int20(v : Int32)
      push_byte((v >> 16) & 0x0F)
      push_byte((v >> 8) & 0xFF)
      push_byte(v & 0xFF)
    end

    private def write_byte_length(len : Int32) : Nil
      if len < 256
        push_byte(BINARY8); push_int8(len)
      elsif len < (1 << 20)
        push_byte(BINARY20); push_int20(len)
      else
        push_byte(BINARY32); push_int_n(len, 4)
      end
    end

    private def index_of_single(s : String) : Int32?
      i = Tokens::SINGLE.index(s)
      i && i > 0 ? i : nil
    end

    private def index_of_double(s : String) : {Int32, Int32}?
      Tokens::DOUBLE.each_with_index do |dict, d|
        i = dict.index(s)
        return {d, i} if i
      end
      nil
    end

    private def valid_nibble?(s : String) : Bool
      return false if s.size > 127
      s.each_char { |c| return false unless (c >= '0' && c <= '9') || c == '-' || c == '.' }
      true
    end

    private def valid_hex?(s : String) : Bool
      return false if s.size > 127
      s.each_char { |c| return false unless (c >= '0' && c <= '9') || (c >= 'A' && c <= 'F') }
      true
    end

    private def pack_nibble(c : Char) : UInt8
      case c
      when '-' then 10_u8
      when '.' then 11_u8
      else (c.ord - '0'.ord).to_u8
      end
    end

    private def pack_hex(c : Char) : UInt8
      if c >= '0' && c <= '9'
        (c.ord - '0'.ord).to_u8
      else
        (10 + c.ord - 'A'.ord).to_u8
      end
    end

    private def write_packed(s : String, type : Int32) : Nil
      push_byte(type)
      rounded = (s.size / 2.0).ceil.to_i
      rounded |= 128 if s.size.odd?
      push_byte(rounded)
      i = 0
      while i < s.size - 1
        packer = type == NIBBLE8 ? ->pack_nibble(Char) : ->pack_hex(Char)
        hi = packer.call(s[i])
        lo = packer.call(s[i + 1])
        push_byte((hi << 4) | lo)
        i += 2
      end
      if s.size.odd?
        packer = type == NIBBLE8 ? ->pack_nibble(Char) : ->pack_hex(Char)
        hi = packer.call(s[s.size - 1])
        push_byte((hi << 4) | 15_u8)
      end
    end

    def write_string(s : String) : Nil
      if m = s.match(/^([\d-]*)(?::(\d+))?@(lid|s\.whatsapp\.net|g\.us|broadcast|newsletter)$/)
        user, server = m[1], m[3]
        device = m[2]?.try(&.to_i) || 0
        if device > 0
          push_byte(247)
          push_byte(server == "lid" ? 1 : 0)
          push_byte(device)
          write_string(user)
        else
          push_byte(250)
          user.empty? ? push_byte(LIST_EMPTY) : write_string(user)
          write_string(server)
        end
      elsif s.ends_with?("@s.whatsapp.net")
        user = s.rchop("@s.whatsapp.net")
        push_byte(250)
        user.empty? ? push_byte(LIST_EMPTY) : write_string(user)
        write_string("s.whatsapp.net")
      elsif i = index_of_single(s)
        push_byte(i)
      elsif pair = index_of_double(s)
        push_byte(DICT0 + pair[0])
        push_byte(pair[1])
      elsif valid_nibble?(s)
        write_packed(s, NIBBLE8)
      elsif valid_hex?(s)
        write_packed(s, HEX8)
      else
        write_byte_length(s.bytesize)
        push_bytes(s.to_slice)
      end
    end

    def write_bytes(b : Bytes) : Nil
      write_byte_length(b.size)
      push_bytes(b)
    end

    private def write_list_start(size : Int32) : Nil
      if size == 0
        push_byte(LIST_EMPTY)
      elsif size < 256
        push_byte(LIST8); push_int8(size)
      else
        push_byte(LIST16); push_int16(size)
      end
    end

    def write_node(n : WANode) : Nil
      has_content = n.content ? 1 : 0
      attrs = n.attrs.reject { |_, v| v.empty? }
      write_list_start(2 * attrs.size + 1 + has_content)
      write_string(n.tag)
      attrs.each do |k, v|
        write_string(k)
        write_string(v)
      end
      case c = n.content
      when String
        write_string(c)
      when Bytes
        write_bytes(c)
      when Array(WANode)
        write_list_start(c.size)
        c.each { |child| write_node(child) }
      end
    end
  end

  def self.encode_node(n : WANode) : Bytes
    e = Encoder.new
    e.write_node(n)
    e.to_slice
  end
end
