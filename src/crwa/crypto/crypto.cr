require "openssl"
require "random/secure"
require "./hmac"

@[Link("crypto")]
lib LibX25519
  fun EVP_PKEY_new_raw_private_key(type : LibC::Int, e : Void*, key : UInt8*, keylen : LibC::SizeT) : Void*
  fun EVP_PKEY_new_raw_public_key(type : LibC::Int, e : Void*, key : UInt8*, keylen : LibC::SizeT) : Void*
  fun EVP_PKEY_get_raw_public_key(pkey : Void*, pub : UInt8*, len : LibC::SizeT*) : LibC::Int
  fun EVP_PKEY_CTX_new(pkey : Void*, e : Void*) : Void*
  fun EVP_PKEY_CTX_free(ctx : Void*)
  fun EVP_PKEY_derive_init(ctx : Void*) : LibC::Int
  fun EVP_PKEY_derive_set_peer(ctx : Void*, peer : Void*) : LibC::Int
  fun EVP_PKEY_derive(ctx : Void*, key : UInt8*, keylen : LibC::SizeT*) : LibC::Int
  fun EVP_PKEY_free(pkey : Void*)
end

module Crwa
  class DuplicateMessage < Exception
  end

  module Crypto
    X25519_NID = 1034
    TAG_SIZE   = 16

    def self.sha256(data : Bytes) : Bytes
      OpenSSL::Digest.new("SHA256").update(data).final
    end

    def self.hmac_sha256(key : Bytes, data : Bytes) : Bytes
      Crwa::Hmac.sha256(key, data)
    end

    def self.keypair : {Bytes, Bytes}
      priv = Random::Secure.random_bytes(32)
      priv[0] &= 248_u8
      priv[31] &= 127_u8
      priv[31] |= 64_u8
      {priv, x25519_public(priv)}
    end

    def self.cbc(encrypting : Bool, key : Bytes, iv : Bytes, data : Bytes) : Bytes
      cipher = OpenSSL::Cipher.new("aes-256-cbc")
      encrypting ? cipher.encrypt : cipher.decrypt
      cipher.key = key
      cipher.iv = iv
      io = IO::Memory.new
      io.write(cipher.update(data))
      io.write(cipher.final)
      io.to_slice
    end

    def self.x25519_public(priv : Bytes) : Bytes
      pkey = LibX25519.EVP_PKEY_new_raw_private_key(X25519_NID, Pointer(Void).null, priv.to_unsafe, priv.size)
      raise "x25519: invalid private key" if pkey.null?
      begin
        pub = Bytes.new(32)
        len = LibC::SizeT.new(32)
        LibX25519.EVP_PKEY_get_raw_public_key(pkey, pub.to_unsafe, pointerof(len))
        pub
      ensure
        LibX25519.EVP_PKEY_free(pkey)
      end
    end

    def self.x25519_shared(priv : Bytes, pub : Bytes) : Bytes
      pkey_priv = LibX25519.EVP_PKEY_new_raw_private_key(X25519_NID, Pointer(Void).null, priv.to_unsafe, priv.size)
      pkey_pub = LibX25519.EVP_PKEY_new_raw_public_key(X25519_NID, Pointer(Void).null, pub.to_unsafe, pub.size)
      raise "x25519: invalid keys" if pkey_priv.null? || pkey_pub.null?
      ctx = LibX25519.EVP_PKEY_CTX_new(pkey_priv, Pointer(Void).null)
      raise "x25519: null context" if ctx.null?
      begin
        raise "x25519: derive_init" if LibX25519.EVP_PKEY_derive_init(ctx) != 1
        raise "x25519: set_peer" if LibX25519.EVP_PKEY_derive_set_peer(ctx, pkey_pub) != 1
        len = LibC::SizeT.new(0)
        LibX25519.EVP_PKEY_derive(ctx, Pointer(UInt8).null, pointerof(len))
        outbuf = Bytes.new(len.to_i32)
        LibX25519.EVP_PKEY_derive(ctx, outbuf.to_unsafe, pointerof(len))
        outbuf
      ensure
        LibX25519.EVP_PKEY_CTX_free(ctx)
        LibX25519.EVP_PKEY_free(pkey_pub)
        LibX25519.EVP_PKEY_free(pkey_priv)
      end
    end

    def self.hkdf(ikm : Bytes, salt : Bytes, info : Bytes, length : Int32) : Bytes
      salt = Bytes.new(32) if salt.empty?
      prk = hmac_sha256(salt, ikm)
      okm = IO::Memory.new
      t = Bytes.empty
      i = 1_u8
      while okm.size < length
        input = IO::Memory.new
        input.write(t)
        input.write(info)
        input.write_byte(i)
        t = hmac_sha256(prk, input.to_slice)
        okm.write(t)
        i += 1
      end
      okm.to_slice[0, length].dup
    end
  end
end

module Crwa
  module Crypto
    def self.md5(data : Bytes) : Bytes
      OpenSSL::Digest.new("MD5").update(data).final
    end
  end
end
