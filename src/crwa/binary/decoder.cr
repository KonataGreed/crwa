require "./tokens"
require "./encoder"

module Crwa
  class Decoder
    def initialize(@data : Bytes)
      @pos = 0
    end

    private def check(n : Int32)
      raise "EOF" if @pos + n > @data.size
    end

    private def read_byte : Int32
      check(1)
      b = @data[@pos]
      @pos += 1
      b.to_i32
    end

    private def read_int_n(n : Int32) : Int32
      check(n)
      v = 0
      n.times { |i| v = (v << 8) | @data[@pos + i] }
      @pos += n
      v
    end

    private def read_int8 : Int32; read_int_n(1); end
    private def read_int16 : Int32; read_int_n(2); end
    private def read_int32 : Int32; read_int_n(4); end

    private def read_int20 : Int32
      check(3)
      v = ((@data[@pos] & 15).to_i32 << 16) + (@data[@pos + 1].to_i32 << 8) + @data[@pos + 2].to_i32
      @pos += 3
      v
    end

    private def unpack_nibble(v : Int32) : Char?
      case v
      when 0..9 then ('0'.ord + v).chr
      when 10   then '-'
      when 11   then '.'
      when 15   then nil
      else raise "invalid nibble #{v}"
      end
    end

    private def unpack_hex(v : Int32) : Char
      case v
      when 0..9  then ('0'.ord + v).chr
      when 10..15 then ('A'.ord + v - 10).chr
      else raise "invalid hex #{v}"
      end
    end

    private def read_packed8(tag : Int32) : String
      start = read_byte
      io = String::Builder.new
      (start & 127).times do
        b = read_byte
        lo = (b & 0xF0) >> 4
        hi = b & 0x0F
        if tag == NIBBLE8
          if c = unpack_nibble(lo); io << c; end
          if c = unpack_nibble(hi); io << c; end
        else
          io << unpack_hex(lo)
          io << unpack_hex(hi)
        end
      end
      text = io.to_s
      tag != NIBBLE8 && start & 128 != 0 ? text.rchop : text
    end

    private def read_list_size(tag : Int32) : Int32
      case tag
      when LIST_EMPTY then 0
      when LIST8 then read_int8
      when LIST16 then read_int16
      else raise "list size with unknown tag #{tag}"
      end
    end

    private def read_bytes_raw(len : Int32) : Bytes
      check(len)
      b = @data[@pos, len].dup
      @pos += len
      b
    end

    # Returns String | Bytes | Array(WANode) | Nil
    def read(as_string : Bool) : String | Bytes | Array(WANode) | Nil
      tag = read_byte
      case tag
      when LIST_EMPTY
        nil
      when LIST8, LIST16
        read_list(tag)
      when BINARY8
        len = read_int8
        b = read_bytes_raw(len)
        as_string ? String.new(b) : b
      when BINARY20
        len = read_int20
        b = read_bytes_raw(len)
        as_string ? String.new(b) : b
      when BINARY32
        len = read_int32
        b = read_bytes_raw(len)
        as_string ? String.new(b) : b
      when 236, 237, 238, 239 # Dictionary0..3
        i = read_int8
        Tokens::DOUBLE[tag - 236][i]
      when 250 # JID_PAIR
        user = read(true)
        server = read(true)
        user ? "#{user}@#{server}" : server.to_s
      when 247 # AD_JID
        agent = read_byte
        device = read_byte
        user = read(true)
        "#{user}:#{device}@#{agent == 1 ? "lid" : "s.whatsapp.net"}"
      when NIBBLE8, HEX8
        read_packed8(tag)
      else
        if tag >= 1 && tag < Tokens::SINGLE.size
          Tokens::SINGLE[tag]
        else
          raise "invalid token #{tag} at position #{@pos}"
        end
      end
    end

    private def read_attributes(n : Int32) : Hash(String, String)
      attrs = {} of String => String
      n.times do
        key = read(true)
        raise "attribute key is not a string" unless key.is_a?(String)
        val = read(true)
        attrs[key] = val.is_a?(String) ? val : (val.is_a?(Bytes) ? String.new(val) : "")
      end
      attrs
    end

    private def read_list(tag : Int32) : Array(WANode)
      size = read_list_size(tag)
      Array(WANode).new(size) { read_node }
    end

    def read_node : WANode
      size = read_int8
      list_size = read_list_size(size)
      raise "invalid node (empty list)" if list_size == 0
      raw_tag = read(true)
      tag = raw_tag.is_a?(String) ? raw_tag : ""
      raise "invalid node (no tag)" if tag.empty?
      attrs = read_attributes((list_size - 1) >> 1)
      if list_size.even?
        content = read(false)
        WANode.new(tag, attrs, content)
      else
        WANode.new(tag, attrs, nil)
      end
    end
  end

  def self.decode_node(data : Bytes) : WANode
    Decoder.new(data).read_node
  end
end
