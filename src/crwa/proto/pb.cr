module Crwa
  record PbField, number : Int32, wire : Int32, value : UInt64 | Bytes do
    def int : Int64
      value.as?(UInt64).try(&.to_i64!) || 0_i64
    end

    def uint : UInt64
      value.as?(UInt64) || 0_u64
    end

    def bool : Bool
      uint != 0
    end

    def bytes : Bytes
      value.as?(Bytes) || Bytes.empty
    end

    def string : String
      String.new(bytes)
    end

    def message : Array(PbField)
      Pb.parse(bytes)
    end
  end

  class Pb
    def initialize
      @io = IO::Memory.new
    end

    def self.build(&block : Pb ->) : Pb
      pb = new
      block.call(pb)
      pb
    end

    def self.from(fields : Hash) : Pb
      pb = new
      fields.each { |number, value| pb.put(number.to_i32, value) }
      pb
    end

    def to_slice : Bytes
      @io.to_slice.dup
    end

    def size : Int32
      @io.size.to_i32
    end

    def empty? : Bool
      @io.size == 0
    end

    private def write_varint(value : UInt64)
      while value >= 0x80
        @io.write_byte(((value & 0x7F) | 0x80).to_u8)
        value >>= 7
      end
      @io.write_byte(value.to_u8)
    end

    private def tag(field : Int32, wire : Int32)
      write_varint((field.to_u64 << 3) | wire.to_u64)
    end

    def int(field : Int32, value : Int) : self
      tag(field, 0)
      write_varint(value.to_u64!)
      self
    end

    def sint(field : Int32, value : Int) : self
      v = value.to_i64
      tag(field, 0)
      write_varint(((v << 1) ^ (v >> 63)).to_u64!)
      self
    end

    def bool(field : Int32, value : Bool) : self
      int(field, value ? 1 : 0)
    end

    def bytes(field : Int32, value : Bytes) : self
      tag(field, 2)
      write_varint(value.size.to_u64)
      @io.write(value)
      self
    end

    def str(field : Int32, value : String) : self
      bytes(field, value.to_slice)
    end

    def msg(field : Int32, value : Pb | Bytes) : self
      bytes(field, value.is_a?(Pb) ? value.to_slice : value)
    end

    def double(field : Int32, value : Float64) : self
      tag(field, 1)
      @io.write_bytes(value, IO::ByteFormat::LittleEndian)
      self
    end

    def float(field : Int32, value : Float32) : self
      tag(field, 5)
      @io.write_bytes(value, IO::ByteFormat::LittleEndian)
      self
    end

    def fixed64(field : Int32, value : Int) : self
      tag(field, 1)
      @io.write_bytes(value.to_u64!, IO::ByteFormat::LittleEndian)
      self
    end

    def fixed32(field : Int32, value : Int) : self
      tag(field, 5)
      @io.write_bytes(value.to_u32!, IO::ByteFormat::LittleEndian)
      self
    end

    def packed(field : Int32, values : Array) : self
      inner = Pb.new
      values.each { |v| inner.write_raw(v.to_u64!) }
      bytes(field, inner.to_slice)
    end

    protected def write_raw(value : UInt64)
      write_varint(value)
    end

    def put(field : Int32, value : String) : self
      str(field, value)
    end

    def put(field : Int32, value : Bytes) : self
      bytes(field, value)
    end

    def put(field : Int32, value : Bool) : self
      bool(field, value)
    end

    def put(field : Int32, value : Int) : self
      int(field, value)
    end

    def put(field : Int32, value : Float64) : self
      double(field, value)
    end

    def put(field : Int32, value : Float32) : self
      float(field, value)
    end

    def put(field : Int32, value : Pb) : self
      msg(field, value)
    end

    def put(field : Int32, value : Hash) : self
      msg(field, Pb.from(value))
    end

    def put(field : Int32, value : Nil) : self
      self
    end

    def put(field : Int32, value : Array) : self
      value.each { |item| put(field, item) }
      self
    end

    def self.parse(data : Bytes) : Array(PbField)
      list = [] of PbField
      pos = 0
      while pos < data.size
        key, pos = read_varint(data, pos)
        number = (key >> 3).to_i32
        wire = (key & 7).to_i32
        case wire
        when 0
          value, pos = read_varint(data, pos)
          list << PbField.new(number, wire, value)
        when 1
          raise "truncated field" if pos + 8 > data.size
          list << PbField.new(number, wire, IO::ByteFormat::LittleEndian.decode(UInt64, data[pos, 8]))
          pos += 8
        when 2
          size, pos = read_varint(data, pos)
          raise "truncated field" if pos + size.to_i32 > data.size
          list << PbField.new(number, wire, data[pos, size.to_i32].dup)
          pos += size.to_i32
        when 5
          raise "truncated field" if pos + 4 > data.size
          list << PbField.new(number, wire, IO::ByteFormat::LittleEndian.decode(UInt32, data[pos, 4]).to_u64)
          pos += 4
        else
          raise "unsupported wire type: #{wire}"
        end
      end
      list
    end

    def self.find(fields : Array(PbField), number : Int32) : PbField?
      fields.find { |f| f.number == number }
    end

    def self.all(fields : Array(PbField), number : Int32) : Array(PbField)
      fields.select { |f| f.number == number }
    end

    private def self.read_varint(data : Bytes, pos : Int32) : {UInt64, Int32}
      result = 0_u64
      shift = 0
      loop do
        raise "varint out of range" if pos >= data.size || shift > 63
        b = data[pos]
        pos += 1
        result |= (b & 0x7F).to_u64 << shift
        break if b < 0x80
        shift += 7
      end
      {result, pos}
    end
  end
end
