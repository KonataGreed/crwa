module Crwa
  module Arm
    # Fixed 64-bit double field (wire type 1), little endian
    def self.double_field(field : Int32, value : Float64) : Bytes
      io = IO::Memory.new
      io.write(varint((field << 3) | 1))
      io.write_bytes(value, IO::ByteFormat::LittleEndian)
      io.to_slice.dup
    end
  end
end
