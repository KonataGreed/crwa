require "openssl"

module Crwa
  module Hmac
    BLOCK = 64

    def self.sha256(key : Bytes, data : Bytes) : Bytes
      k = key.size > BLOCK ? OpenSSL::Digest.new("SHA256").update(key).final : key
      k = k.dup
      k = Bytes.new(BLOCK, 0_u8).tap { |b| k.each_with_index { |v, i| b[i] = v } } if k.size < BLOCK
      ipad = Bytes.new(BLOCK) { |i| k[i] ^ 0x36_u8 }
      opad = Bytes.new(BLOCK) { |i| k[i] ^ 0x5c_u8 }
      inner = OpenSSL::Digest.new("SHA256").update(ipad).update(data).final
      OpenSSL::Digest.new("SHA256").update(opad).update(inner).final
    end
  end
end
