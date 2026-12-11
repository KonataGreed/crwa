module Crwa
  class ArmBuilder
    def initialize
      @buf = IO::Memory.new
    end

    def to_slice : Bytes
      @buf.to_slice
    end

    private def varint(n : UInt64) : Bytes
      io = IO::Memory.new
      v = n
      while v >= 0x80
        io.write_byte(((v & 0x7F) | 0x80).to_u8)
        v >>= 7
      end
      io.write_byte(v.to_u8)
      io.to_slice
    end

    def varint_field(field : Int32, value : Int) : Nil
      @buf.write(varint(((field.to_u64 << 3) | 0)))
      @buf.write(varint(value.to_u64))
    end

    def bool_field(field : Int32, value : Bool) : Nil
      varint_field(field, value ? 1 : 0)
    end

    def bytes_field(field : Int32, data : Bytes) : Nil
      @buf.write(varint(((field.to_u64 << 3) | 2)))
      @buf.write(varint(data.size.to_u64))
      @buf.write(data)
    end

    def string_field(field : Int32, s : String) : Nil
      bytes_field(field, s.to_slice)
    end

    def message_field(field : Int32, msg : Bytes) : Nil
      bytes_field(field, msg)
    end
  end
end
