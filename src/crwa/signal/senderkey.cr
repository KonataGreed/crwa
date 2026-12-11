require "../disk"
require "json"
require "random/secure"
require "../crypto/crypto"
require "../crypto/xeddsa"
require "../arm/arm"
require "../arm/builder"

module Crwa
  class SenderKey
    include JSON::Serializable
    property id : UInt32
    property iteration : UInt32 = 0_u32
    property chain : String
    property signing_pub : String
    property signing_priv : String = ""
    property skipped : Hash(String, String) = {} of String => String

    def initialize(@id, @chain, @signing_pub, @signing_priv = "")
    end
  end

  class SenderKeyStore
    VERSION  = 0x33_u8
    MAX_SKIP = 2000

    class Data
      include JSON::Serializable
      property keys : Hash(String, SenderKey) = {} of String => SenderKey
      property shared : Hash(String, Array(String)) = {} of String => Array(String)

      def initialize
      end
    end

    def initialize(@path : String)
      @data = File.exists?(@path) ? Data.from_json(File.read(@path)) : Data.new
    end

    def shared?(group : String, jid : String) : Bool
      @data.shared[group]?.try(&.includes?(clean(jid))) || false
    end

    def mark_shared(group : String, jids : Array(String))
      list = (@data.shared[group] ||= [] of String)
      jids.each { |jid| list << clean(jid) unless list.includes?(clean(jid)) }
      save
    end

    def unshare(group : String, jid : String)
      @data.shared[group]?.try(&.delete(clean(jid)))
      save
    end

    # Distribution message with the current state of our chain
    def distribution(group : String) : Bytes
      key = own(group)
      b = ArmBuilder.new
      b.varint_field(1, key.id)
      b.varint_field(2, key.iteration)
      b.bytes_field(3, key.chain.hexbytes)
      b.bytes_field(4, Bytes[5_u8] + key.signing_pub.hexbytes)
      Bytes[VERSION] + b.to_slice
    end

    def add(group : String, sender : String, data : Bytes)
      f = Arm.fields(data[1, data.size - 1])
      signing = f[4].as(Bytes)
      key = SenderKey.new(Arm.uint(f, 1).to_u32, f[3].as(Bytes).hexstring,
        (signing.size == 33 ? signing[1, 32] : signing).hexstring)
      key.iteration = Arm.uint(f, 2).to_u32
      name = "#{group}|#{clean(sender)}"
      current = @data.keys[name]?
      return if current && current.id == key.id && current.iteration >= key.iteration
      @data.keys[name] = key
      save
    end

    def encrypt(group : String, plain : Bytes) : Bytes
      key = own(group)
      seed, chain = advance(key.chain.hexbytes)
      iv, cipher_key = derive(seed)
      pad = Random::Secure.rand(1..16)

      b = ArmBuilder.new
      b.varint_field(1, key.id)
      b.varint_field(2, key.iteration)
      b.bytes_field(3, Crypto.cbc(true, cipher_key, iv, plain + Bytes.new(pad, pad.to_u8)))
      body = Bytes[VERSION] + b.to_slice

      signature = XEdDSA.sign(key.signing_priv.hexbytes, body)
      key.chain = chain.hexstring
      key.iteration += 1
      save
      body + signature
    end

    def decrypt(group : String, sender : String, data : Bytes) : Bytes
      raise "sender key message too short" if data.size < 65
      key = @data.keys["#{group}|#{clean(sender)}"]? || raise "no sender key from #{sender}"
      body = data[0, data.size - 64]
      raise "invalid sender key signature" unless XEdDSA.verify(key.signing_pub.hexbytes, body, data[data.size - 64, 64])

      f = Arm.fields(body[1, body.size - 1])
      raise "sender key id mismatch" unless Arm.uint(f, 1) == key.id
      iv, cipher_key = derive(seed_for(key, Arm.uint(f, 2).to_u32))
      plain = Crypto.cbc(false, cipher_key, iv, f[3].as(Bytes))
      save
      plain[0, plain.size - plain[plain.size - 1]]
    end

    private def own(group : String) : SenderKey
      name = "own|#{group}"
      @data.keys[name]? || begin
        priv, pub = Crypto.keypair
        key = SenderKey.new(Random::Secure.rand(1..0x7FFFFFFF).to_u32,
          Random::Secure.random_bytes(32).hexstring, pub.hexstring, priv.hexstring)
        @data.keys[name] = key
        save
        key
      end
    end

    private def seed_for(key : SenderKey, iteration : UInt32) : Bytes
      key.skipped.delete(iteration.to_s).try { |stored| return stored.hexbytes }
      raise DuplicateMessage.new("duplicate message") if iteration < key.iteration
      raise "gap too large" if iteration - key.iteration > MAX_SKIP

      chain = key.chain.hexbytes
      while key.iteration < iteration
        seed, chain = advance(chain)
        key.skipped[key.iteration.to_s] = seed.hexstring
        key.iteration += 1
      end
      while key.skipped.size > MAX_SKIP
        key.skipped.shift
      end
      seed, chain = advance(chain)
      key.chain = chain.hexstring
      key.iteration += 1
      seed
    end

    private def advance(chain : Bytes) : {Bytes, Bytes}
      {Crypto.hmac_sha256(chain, Bytes[1_u8]), Crypto.hmac_sha256(chain, Bytes[2_u8])}
    end

    private def derive(seed : Bytes) : {Bytes, Bytes}
      okm = Crypto.hkdf(seed, Bytes.empty, "WhisperGroup".to_slice, 48)
      {okm[0, 16], okm[16, 32]}
    end

    private def clean(jid : String) : String
      jid.sub(":0@", "@")
    end

    private def save
      Disk.write(@path, @data.to_json)
    end
  end
end
