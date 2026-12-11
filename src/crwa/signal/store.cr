require "../disk"
require "json"
require "base64"
require "openssl/cipher"
require "random/secure"
require "../crypto/crypto"
require "../arm/arm"
require "../arm/builder"

module Crwa
  class SignalSession
    include JSON::Serializable
    property their_identity : String = ""
    property base_key : String = ""
    property root : String = ""
    property their_ratchet : String = ""
    property our_priv : String = ""
    property recv_ck : String = ""
    property recv_n : UInt32 = 0_u32
    property send_ck : String = ""
    property send_n : UInt32 = 0_u32
    property prev_n : UInt32 = 0_u32
    property skipped : Hash(String, String) = {} of String => String

    property pre_id : UInt32? = nil
    property skey_id : UInt32? = nil

    def initialize
    end
  end

  class SignalStore
    @sessions : Hash(String, SignalSession)

    def initialize(@path : String, @prekey_path : String, @identity_priv : Bytes,
                   @identity_pub : Bytes, @skey_priv : Bytes)
      @sessions = File.exists?(@path) ? Hash(String, SignalSession).from_json(File.read(@path)) : {} of String => SignalSession
      @sessions = @sessions.transform_keys(&.sub(":0@", "@"))
    end

    private def key33(pub : Bytes) : Bytes
      Bytes[5_u8] + pub
    end

    private def strip(key : Bytes) : Bytes
      key.size == 33 ? key[1, 32] : key
    end

    private def keypair : {Bytes, Bytes}
      Crypto.keypair
    end

    private def ratchet(root : Bytes, priv : Bytes, pub : Bytes) : {Bytes, Bytes}
      okm = Crypto.hkdf(Crypto.x25519_shared(priv, pub), root, "WhisperRatchet".to_slice, 64)
      {okm[0, 32], okm[32, 32]}
    end

    private def seed(ck : Bytes) : {Bytes, Bytes}
      {Crypto.hmac_sha256(ck, Bytes[1_u8]), Crypto.hmac_sha256(ck, Bytes[2_u8])}
    end

    private def message_keys(s : Bytes) : {Bytes, Bytes, Bytes}
      okm = Crypto.hkdf(s, Bytes.empty, "WhisperMessageKeys".to_slice, 80)
      {okm[0, 32], okm[32, 32], okm[64, 16]}
    end

    private def prekeys : Hash(String, String)
      Hash(String, String).from_json(File.read(@prekey_path))
    end

    def prekey_count : Int32
      File.exists?(@prekey_path) ? prekeys.size : 0
    end

    private def consume_prekey(id : UInt64)
      remaining = prekeys
      remaining.delete(id.to_s)
      Disk.write(@prekey_path, remaining.to_json)
    end

    private def new_session(pk : Hash(Int32, Bytes | UInt64)) : SignalSession
      base = strip(pk[2].as(Bytes))
      identity = strip(pk[3].as(Bytes))
      secret = IO::Memory.new
      secret.write(Bytes.new(32, 0xFF_u8))
      secret.write(Crypto.x25519_shared(@skey_priv, identity))
      secret.write(Crypto.x25519_shared(@identity_priv, base))
      secret.write(Crypto.x25519_shared(@skey_priv, base))
      if id = pk[1]?
        secret.write(Crypto.x25519_shared(Base64.decode(prekeys[id.as(UInt64).to_s]? || raise "unknown prekey"), base))
      end
      okm = Crypto.hkdf(secret.to_slice, Bytes.empty, "WhisperText".to_slice, 64)
      s = SignalSession.new
      s.their_identity = identity.hexstring
      s.base_key = base.hexstring
      s.root = okm[0, 32].hexstring
      s.our_priv = @skey_priv.hexstring
      s
    end

    def decrypt(jid : String, kind : String, data : Bytes) : Bytes
      jid = jid.sub(":0@", "@")
      old = @sessions[jid]?
      consumed = nil
      if kind == "pkmsg"
        pk = Arm.fields(data[1, data.size - 1])
        base = strip(pk[2].as(Bytes)).hexstring
        if old && old.base_key == base
          s = SignalSession.from_json(old.to_json)
        else
          s = new_session(pk)
          consumed = pk[1]?.try(&.as(UInt64))
        end
        data = pk[4].as(Bytes)
      else
        s = SignalSession.from_json((old || raise "no session with #{jid}").to_json)
      end

      body = data[0, data.size - 8]
      m = Arm.fields(body[1, body.size - 1])
      their = strip(m[1].as(Bytes))
      counter = (m[2]?.try(&.as(UInt64)) || 0_u64).to_u32

      if s.their_ratchet != their.hexstring && !s.skipped.has_key?("#{their.hexstring}:#{counter}")
        root, recv = ratchet(s.root.hexbytes, s.our_priv.hexbytes, their)
        priv, _ = keypair
        root, send_ck = ratchet(root, priv, their)
        s.prev_n = s.send_n
        s.send_n = 0_u32
        s.recv_n = 0_u32
        s.root = root.hexstring
        s.recv_ck = recv.hexstring
        s.send_ck = send_ck.hexstring
        s.our_priv = priv.hexstring
        s.their_ratchet = their.hexstring
      end

      id = "#{their.hexstring}:#{counter}"
      if stored = s.skipped.delete(id)
        mk = stored.hexbytes
      else
        raise DuplicateMessage.new("duplicate message") if counter < s.recv_n
        raise "gap too large" if counter - s.recv_n > 2000
        ck = s.recv_ck.hexbytes
        while s.recv_n < counter
          skipped, ck = seed(ck)
          s.skipped["#{their.hexstring}:#{s.recv_n}"] = skipped.hexstring
          s.recv_n += 1
        end
        mk, ck = seed(ck)
        s.recv_ck = ck.hexstring
        s.recv_n += 1
      end

      cipher_key, mac_key, iv = message_keys(mk)
      mac = Crypto.hmac_sha256(mac_key, key33(s.their_identity.hexbytes) + key33(@identity_pub) + body)[0, 8]
      raise "invalid MAC" unless mac == data[data.size - 8, 8]
      plain = Crypto.cbc(false, cipher_key, iv, m[4].as(Bytes))
      s.pre_id = s.skey_id = nil
      @sessions[jid] = s
      save
      consumed.try { |id| consume_prekey(id) }
      plain[0, plain.size - plain[plain.size - 1]]
    end

    def session?(jid : String) : Bool
      @sessions.has_key?(jid)
    end

    # Starts a session (X3DH) from the other device's public keys
    def create(jid : String, identity : Bytes, signed : Bytes, skey_id : UInt32,
               one_time : Bytes?, pre_id : UInt32?)
      base_priv, base_pub = keypair
      secret = IO::Memory.new
      secret.write(Bytes.new(32, 0xFF_u8))
      secret.write(Crypto.x25519_shared(@identity_priv, signed))
      secret.write(Crypto.x25519_shared(base_priv, identity))
      secret.write(Crypto.x25519_shared(base_priv, signed))
      one_time.try { |k| secret.write(Crypto.x25519_shared(base_priv, k)) }
      okm = Crypto.hkdf(secret.to_slice, Bytes.empty, "WhisperText".to_slice, 64)

      priv, _ = keypair
      root, send_ck = ratchet(okm[0, 32], priv, signed)
      s = SignalSession.new
      s.their_identity = identity.hexstring
      s.their_ratchet = signed.hexstring
      s.base_key = base_pub.hexstring
      s.root = root.hexstring
      s.recv_ck = okm[32, 32].hexstring
      s.send_ck = send_ck.hexstring
      s.our_priv = priv.hexstring
      s.skey_id = skey_id
      s.pre_id = pre_id
      @sessions[jid.sub(":0@", "@")] = s
      save
    end

    def encrypt(jid : String, plain : Bytes, regid : Bytes) : {String, Bytes}
      s = @sessions[jid.sub(":0@", "@")]? || raise "no session with #{jid}"
      pad = Random::Secure.rand(1..16)
      mk, ck = seed(s.send_ck.hexbytes)
      cipher_key, mac_key, iv = message_keys(mk)

      b = ArmBuilder.new
      b.bytes_field(1, key33(Crypto.x25519_public(s.our_priv.hexbytes)))
      b.varint_field(2, s.send_n)
      b.varint_field(3, s.prev_n)
      b.bytes_field(4, Crypto.cbc(true, cipher_key, iv, plain + Bytes.new(pad, pad.to_u8)))
      body = Bytes[0x33_u8] + b.to_slice
      mac = Crypto.hmac_sha256(mac_key, key33(@identity_pub) + key33(s.their_identity.hexbytes) + body)[0, 8]
      s.send_ck = ck.hexstring
      s.send_n += 1
      save

      signed_id = s.skey_id
      return {"msg", body + mac} unless signed_id

      pk = ArmBuilder.new
      s.pre_id.try { |id| pk.varint_field(1, id) }
      pk.bytes_field(2, key33(s.base_key.hexbytes))
      pk.bytes_field(3, key33(@identity_pub))
      pk.bytes_field(4, body + mac)
      pk.varint_field(5, regid.reduce(0_u32) { |n, x| (n << 8) | x })
      pk.varint_field(6, signed_id)
      {"pkmsg", Bytes[0x33_u8] + pk.to_slice}
    end

    private def save
      Disk.write(@path, @sessions.to_json)
    end
  end
end
