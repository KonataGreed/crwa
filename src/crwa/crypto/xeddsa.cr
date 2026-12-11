require "./ed25519"
require "openssl"
require "random/secure"

module Crwa
  module XEdDSA
    NONCE_PREFIX = Bytes.new(32, 0xFE_u8)

    # Edwards public key from the X25519 private key (sign bit forced to even)
    def self.public_from_private(priv32 : Bytes) : {Ed25519::Point, BigInt}
      a0 = Ed25519.bytes_to_int(priv32)
      point = Ed25519.scalar_mult(a0, Ed25519.base)
      a = (point.x & 1) == 1 ? (Ed25519::L - (a0 % Ed25519::L)) : a0
      apub = Ed25519.scalar_mult(a, Ed25519.base)
      {apub, a}
    end

    def self.sign(priv32 : Bytes, msg : Bytes) : Bytes
      apub, a = public_from_private(priv32)
      a_bytes = Ed25519.int_to_bytes(a % Ed25519::L, 32)
      random64 = Random::Secure.random_bytes(64)

      nonce_in = IO::Memory.new
      nonce_in.write(NONCE_PREFIX)
      nonce_in.write(a_bytes)
      nonce_in.write(random64)
      nonce_in.write(msg)
      r = Ed25519.bytes_to_int(Ed25519.sha512(nonce_in.to_slice)) % Ed25519::L

      rpoint = Ed25519.scalar_mult(r, Ed25519.base)
      renc = Ed25519.encode(rpoint)
      aenc = Ed25519.encode(apub)

      h_in = IO::Memory.new
      h_in.write(renc)
      h_in.write(aenc)
      h_in.write(msg)
      h = Ed25519.bytes_to_int(Ed25519.sha512(h_in.to_slice)) % Ed25519::L

      s = (r + h * a) % Ed25519::L
      senc = Ed25519.int_to_bytes(s, 32)

      out = IO::Memory.new
      out.write(renc)
      out.write(senc)
      out.to_slice
    end

    # pub_u: X25519 public key (Montgomery u coordinate), 32 bytes
    def self.verify(pub_u : Bytes, msg : Bytes, sig : Bytes) : Bool
      raise "signature must be 64 bytes" if sig.size != 64
      u = Ed25519.bytes_to_int(pub_u)
      y = ((u - 1) % Ed25519::P + Ed25519::P) % Ed25519::P * Ed25519.inv((u + 1) % Ed25519::P) % Ed25519::P
      apub = Ed25519::Point.new(Ed25519.recover_x(y, 0), y)

      renc = sig[0, 32]
      senc = sig[32, 32]
      r = Ed25519.decode(renc)
      s = Ed25519.bytes_to_int(senc) % Ed25519::L

      h_in = IO::Memory.new
      h_in.write(renc)
      h_in.write(Ed25519.encode(apub))
      h_in.write(msg)
      h = Ed25519.bytes_to_int(Ed25519.sha512(h_in.to_slice)) % Ed25519::L

      sb = Ed25519.scalar_mult(s, Ed25519.base)
      ha = Ed25519.scalar_mult(h, apub)
      rhs = Ed25519.add(r, ha)
      sb.x == rhs.x && sb.y == rhs.y
    end
  end
end
