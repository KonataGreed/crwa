require "openssl/cipher"

module Crwa
  module Gcm
    TAG  = 16
    POLY = 0xE100000000000000_u64

    def self.encrypt(key : Bytes, iv : Bytes, aad : Bytes, plain : Bytes) : Bytes
      check(key, iv)
      body = stream(key, counter(iv, 2_u8), plain)
      result = Bytes.new(body.size + TAG)
      body.copy_to(result)
      tag(key, iv, aad, body).copy_to(result[body.size, TAG])
      result
    end

    def self.decrypt(key : Bytes, iv : Bytes, aad : Bytes, data : Bytes) : Bytes
      check(key, iv)
      raise "gcm: data too short" if data.size < TAG
      size = data.size - TAG
      body = data[0, size]
      expected = tag(key, iv, aad, body)
      diff = 0_u8
      TAG.times { |i| diff |= expected[i] ^ data[size + i] }
      raise "gcm: authentication failed" unless diff == 0
      stream(key, counter(iv, 2_u8), body)
    end

    private def self.check(key : Bytes, iv : Bytes)
      raise "gcm: the key must be 32 bytes" unless key.size == 32
      raise "gcm: the iv must be 12 bytes" unless iv.size == 12
    end

    private def self.counter(iv : Bytes, value : UInt8) : Bytes
      block = Bytes.new(16, 0_u8)
      iv.copy_to(block)
      block[15] = value
      block
    end

    private def self.stream(key : Bytes, block : Bytes, data : Bytes) : Bytes
      return Bytes.empty if data.empty?
      cipher = OpenSSL::Cipher.new("aes-256-ctr")
      cipher.encrypt
      cipher.key = key
      cipher.iv = block
      io = IO::Memory.new
      io.write(cipher.update(data))
      io.write(cipher.final)
      io.to_slice
    end

    private def self.word(data : Bytes, offset : Int32) : UInt64
      value = 0_u64
      8.times { |i| value = (value << 8) | data[offset + i] }
      value
    end

    private def self.multiply(xh : UInt64, xl : UInt64, hh : UInt64, hl : UInt64) : {UInt64, UInt64}
      zh = 0_u64
      zl = 0_u64
      vh = hh
      vl = hl
      128.times do |i|
        bit = i < 64 ? (xh >> (63 - i)) & 1 : (xl >> (127 - i)) & 1
        if bit == 1
          zh ^= vh
          zl ^= vl
        end
        low = vl & 1
        vl = (vl >> 1) | (vh << 63)
        vh >>= 1
        vh ^= POLY if low == 1
      end
      {zh, zl}
    end

    private def self.tag(key : Bytes, iv : Bytes, aad : Bytes, body : Bytes) : Bytes
      zero = Bytes.new(16, 0_u8)
      h = stream(key, zero, zero)
      hh = word(h, 0)
      hl = word(h, 8)
      yh = 0_u64
      yl = 0_u64
      {aad, body}.each do |part|
        pos = 0
        while pos < part.size
          block = Bytes.new(16, 0_u8)
          part[pos, Math.min(16, part.size - pos)].copy_to(block)
          yh, yl = multiply(yh ^ word(block, 0), yl ^ word(block, 8), hh, hl)
          pos += 16
        end
      end
      yh, yl = multiply(yh ^ (aad.size.to_u64 * 8), yl ^ (body.size.to_u64 * 8), hh, hl)
      mask = stream(key, counter(iv, 1_u8), zero)
      result = Bytes.new(TAG)
      8.times do |i|
        shift = 56 - 8 * i
        result[i] = ((yh >> shift) & 0xFF).to_u8 ^ mask[i]
        result[8 + i] = ((yl >> shift) & 0xFF).to_u8 ^ mask[8 + i]
      end
      result
    end
  end
end
