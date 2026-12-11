require "big"
require "openssl"

module Crwa
  module Ed25519
    P  = BigInt.new("57896044618658097711785492504343953926634992332820282019728792003956564819949")
    D  = BigInt.new("37095705934669439343138083508754565189542113879843219016388785533085940283555")
    L  = BigInt.new("7237005577332262213973186563042994240857116359379907606001950938285454250989")
    BX = BigInt.new("15112221349535400772501151409588531511454012693041857206046113283949847762202")
    BY = BigInt.new("46316835694926478169428394003475163141307993866256225615783033603165251855960")

    D2 = D * 2 % P

    record Point, x : BigInt, y : BigInt
    private record Ext, x : BigInt, y : BigInt, z : BigInt, t : BigInt

    class_getter base : Point = Point.new(BX % P, BY % P)
    class_getter identity : Point = Point.new(BigInt.new(0), BigInt.new(1))

    def self.modpow(base : BigInt, exp : BigInt, mod : BigInt) : BigInt
      result = BigInt.new(1)
      b = base % mod
      e = exp
      while e > 0
        result = (result * b) % mod if (e & 1) == 1
        e >>= 1
        b = (b * b) % mod
      end
      result
    end

    def self.inv(a : BigInt) : BigInt
      modpow(((a % P) + P) % P, P - 2, P)
    end

    def self.add(p1 : Point, p2 : Point) : Point
      x1, y1, x2, y2 = p1.x, p1.y, p2.x, p2.y
      x1y2 = x1 * y2 % P
      x2y1 = x2 * y1 % P
      y1y2 = y1 * y2 % P
      x1x2 = x1 * x2 % P
      dm = D * x1x2 % P * y1y2 % P
      x3 = (x1y2 + x2y1) % P * inv((1 + dm) % P) % P
      y3 = (y1y2 + x1x2) % P * inv(((1 - dm) % P + P) % P) % P
      Point.new((x3 % P + P) % P, (y3 % P + P) % P)
    end

    private def self.ext_add(a : Ext, b : Ext) : Ext
      aa = (a.y - a.x) * (b.y - b.x) % P
      bb = (a.y + a.x) * (b.y + b.x) % P
      cc = a.t * D2 % P * b.t % P
      dd = a.z * 2 * b.z % P
      e, f, g, h = bb - aa, dd - cc, dd + cc, bb + aa
      Ext.new(e * f % P, g * h % P, f * g % P, e * h % P)
    end

    def self.scalar_mult(k : BigInt, point : Point) : Point
      result = Ext.new(BigInt.new(0), BigInt.new(1), BigInt.new(1), BigInt.new(0))
      addend = Ext.new(point.x, point.y, BigInt.new(1), point.x * point.y % P)
      e = k
      while e > 0
        result = ext_add(result, addend) if (e & 1) == 1
        addend = ext_add(addend, addend)
        e >>= 1
      end
      zi = inv(result.z)
      Point.new(result.x * zi % P, result.y * zi % P)
    end

    def self.recover_x(y : BigInt, sign : Int32) : BigInt
      yy = y * y % P
      xx = (((yy - 1) % P + P) % P) * inv(((D * yy + 1) % P + P) % P) % P
      x = modpow(xx, (P + 3) // 8, P)
      x = (x * modpow(BigInt.new(2), (P - 1) // 4, P)) % P if (x * x - xx) % P != 0
      x = (P - x) % P if (x & 1) != sign
      x
    end

    def self.bytes_to_int(b : Bytes) : BigInt
      r = BigInt.new(0)
      (b.size - 1).downto(0) { |i| r = (r << 8) | b[i] }
      r
    end

    def self.int_to_bytes(n : BigInt, len : Int32) : Bytes
      bytes = Bytes.new(len, 0_u8)
      tmp = n
      len.times { |i| bytes[i] = (tmp & 0xFF).to_u8; tmp >>= 8 }
      bytes
    end

    def self.encode(p : Point) : Bytes
      b = int_to_bytes(p.y, 32)
      b[31] |= 0x80_u8 if (p.x & 1) == 1
      b
    end

    def self.sha512(data : Bytes) : Bytes
      OpenSSL::Digest.new("SHA512").update(data).final
    end

    def self.verify_slow(pub : Bytes, msg : Bytes, sig : Bytes) : Bool
      return false unless pub.size == 32 && sig.size == 64
      s = bytes_to_int(sig[32, 32])
      return false if s >= L
      h = bytes_to_int(sha512(sig[0, 32] + pub + msg)) % L
      rhs = add(decode(sig[0, 32]), scalar_mult(h, decode(pub)))
      sb = scalar_mult(s, base)
      sb.x == rhs.x && sb.y == rhs.y
    end

    def self.decode(b : Bytes) : Point
      full = bytes_to_int(b)
      sign = ((full >> 255) & 1).to_i32
      y = full & ((BigInt.new(1) << 255) - 1)
      Point.new(recover_x(y, sign), y)
    end
  end
end

lib LibCrypto
  fun crwa_pkey_new = EVP_PKEY_new_raw_public_key(type : Int32, e : Void*, key : UInt8*, len : LibC::SizeT) : Void*
  fun crwa_pkey_free = EVP_PKEY_free(pkey : Void*) : Nil
  fun crwa_verify_init = EVP_DigestVerifyInit(ctx : Void*, pctx : Void*, md : Void*, e : Void*, pkey : Void*) : Int32
  fun crwa_verify = EVP_DigestVerify(ctx : Void*, sig : UInt8*, siglen : LibC::SizeT, tbs : UInt8*, tbslen : LibC::SizeT) : Int32
end

module Crwa
  module Ed25519
    def self.verify(pub : Bytes, msg : Bytes, sig : Bytes) : Bool
      return false unless pub.size == 32 && sig.size == 64
      pkey = LibCrypto.crwa_pkey_new(1087, Pointer(Void).null, pub.to_unsafe, 32)
      return false if pkey.null?
      ctx = LibCrypto.evp_md_ctx_new
      begin
        c = ctx.as(Void*)
        return false unless LibCrypto.crwa_verify_init(c, Pointer(Void).null, Pointer(Void).null, Pointer(Void).null, pkey) == 1
        LibCrypto.crwa_verify(c, sig.to_unsafe, 64, msg.to_unsafe, msg.size) == 1
      ensure
        LibCrypto.evp_md_ctx_free(ctx)
        LibCrypto.crwa_pkey_free(pkey)
      end
    end
  end
end
