module Crwa
  module Arm
    def self.varint(n : Int64 | UInt64 | Int32) : Bytes
      io = IO::Memory.new
      v = n.to_u64
      while v >= 0x80
        io.write_byte(((v & 0x7F) | 0x80).to_u8)
        v >>= 7
      end
      io.write_byte(v.to_u8)
      io.to_slice.dup
    end

    # Wire type 2 field (bytes or nested message)
    def self.bytes_field(field : Int32, data : Bytes) : Bytes
      io = IO::Memory.new
      io.write(varint((field << 3) | 2))
      io.write(varint(data.size))
      io.write(data)
      io.to_slice.dup
    end

    private def self.read_varint(data : Bytes, pos : Int32) : {UInt64, Int32}
      result = 0_u64
      shift = 0
      loop do
        raise "varint out of range" if pos >= data.size
        b = data[pos]
        pos += 1
        result |= (b & 0x7F).to_u64 << shift
        break if b < 0x80
        shift += 7
      end
      {result, pos}
    end

    # Returns length-delimited (wire type 2) fields by field number
    def self.decode(data : Bytes) : Hash(Int32, Bytes)
      fields = {} of Int32 => Bytes
      pos = 0
      while pos < data.size
        key, pos = read_varint(data, pos)
        field = (key >> 3).to_i32
        case key & 7
        when 0
          _, pos = read_varint(data, pos)
        when 1
          pos += 8
        when 2
          len, pos = read_varint(data, pos)
          fields[field] = data[pos, len.to_i32].dup
          pos += len.to_i32
        when 5
          pos += 4
        else
          raise "unsupported wire type: #{key & 7}"
        end
      end
      fields
    end

    # All scalar fields: bytes (wire 2) or varint (wire 0)
    def self.fields(data : Bytes) : Hash(Int32, Bytes | UInt64)
      fields = {} of Int32 => Bytes | UInt64
      pos = 0
      while pos < data.size
        key, pos = read_varint(data, pos)
        field = (key >> 3).to_i32
        case key & 7
        when 0
          fields[field], pos = read_varint(data, pos)
        when 1
          pos += 8
        when 2
          len, pos = read_varint(data, pos)
          fields[field] = data[pos, len.to_i32].dup
          pos += len.to_i32
        when 5
          pos += 4
        else
          raise "unsupported wire type: #{key & 7}"
        end
      end
      fields
    end

    def self.uint(fields : Hash(Int32, Bytes | UInt64), n : Int32) : UInt64
      fields[n]?.try(&.as?(UInt64)) || 0_u64
    end
  end
end
