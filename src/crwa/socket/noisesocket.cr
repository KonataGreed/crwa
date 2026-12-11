require "../crypto/gcm"

module Crwa
  class NoiseSocket
    def initialize(@write_key : Bytes, @read_key : Bytes)
      @write_counter = 0_u32
      @read_counter = 0_u32
    end

    private def iv(count : UInt32) : Bytes
      v = Bytes.new(12, 0_u8)
      v[8] = ((count >> 24) & 0xFF).to_u8
      v[9] = ((count >> 16) & 0xFF).to_u8
      v[10] = ((count >> 8) & 0xFF).to_u8
      v[11] = (count & 0xFF).to_u8
      v
    end

    def encrypt(plain : Bytes) : Bytes
      ct = Gcm.encrypt(@write_key, iv(@write_counter), Bytes.empty, plain)
      @write_counter += 1
      ct
    end

    def decrypt(ct : Bytes) : Bytes
      pt = Gcm.decrypt(@read_key, iv(@read_counter), Bytes.empty, ct)
      @read_counter += 1
      pt
    end
  end
end
