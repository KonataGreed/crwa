require "../crypto/crypto"
require "../crypto/gcm"

module Crwa
  class Noise
    PATTERN = "Noise_XX_25519_AESGCM_SHA256\0\0\0\0"

    getter hash : Bytes
    getter salt : Bytes
    @key : Bytes
    @counter : UInt32 = 0_u32

    def initialize(pattern : String, header : Bytes)
      data = pattern.to_slice
      @hash = data.size == 32 ? data.dup : Crypto.sha256(data)
      @salt = @hash.dup
      @key = @hash.dup
      authenticate(header)
    end

    def authenticate(data : Bytes)
      buf = IO::Memory.new
      buf.write(@hash)
      buf.write(data)
      @hash = Crypto.sha256(buf.to_slice)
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
      ct = Gcm.encrypt(@key, iv(@counter), @hash, plain)
      @counter += 1
      authenticate(ct)
      ct
    end

    def decrypt(ct : Bytes) : Bytes
      pt = Gcm.decrypt(@key, iv(@counter), @hash, ct)
      @counter += 1
      authenticate(ct)
      pt
    end

    private def extract_and_expand(salt : Bytes, data : Bytes) : {Bytes, Bytes}
      okm = Crypto.hkdf(data, salt, Bytes.empty, 64)
      {okm[0, 32].dup, okm[32, 32].dup}
    end

    def mix_into_key(data : Bytes)
      @counter = 0_u32
      write, read = extract_and_expand(@salt, data)
      @salt = write
      @key = read
    end

    def mix_shared_secret(priv : Bytes, pub : Bytes)
      mix_into_key(Crypto.x25519_shared(priv, pub))
    end

    def finish_keys : {Bytes, Bytes}
      extract_and_expand(@salt, Bytes.empty)
    end
  end
end
