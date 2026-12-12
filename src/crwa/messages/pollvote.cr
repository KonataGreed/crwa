require "../crypto/crypto"
require "../crypto/gcm"
require "../proto/pb"

module Crwa
  module PollCrypto
    def self.key(secret : Bytes, poll_id : String, creator : String, voter : String) : Bytes
      base = Crypto.hmac_sha256(Bytes.new(32), secret)
      sign = poll_id.to_slice + creator.to_slice + voter.to_slice + "Poll Vote".to_slice + Bytes[1_u8]
      Crypto.hmac_sha256(base, sign)
    end

    def self.aad(poll_id : String, voter : String) : Bytes
      "#{poll_id}\u0000#{voter}".to_slice
    end

    def self.decrypt(secret : Bytes, poll_id : String, creator : String, voter : String,
                     payload : Bytes, iv : Bytes) : Array(Bytes)
      plain = Gcm.decrypt(key(secret, poll_id, creator, voter), iv, aad(poll_id, voter), payload)
      Pb.parse(plain).select { |f| f.number == 1 }.map(&.bytes)
    end

    def self.encrypt(secret : Bytes, poll_id : String, creator : String, voter : String,
                     hashes : Array(Bytes), iv : Bytes) : Bytes
      vote = Pb.new
      hashes.each { |hash| vote.bytes(1, hash) }
      Gcm.encrypt(key(secret, poll_id, creator, voter), iv, aad(poll_id, voter), vote.to_slice)
    end

    def self.hash(option : String) : Bytes
      Crypto.sha256(option.to_slice)
    end

    def self.names(hashes : Array(Bytes), options : Array(String)) : Array(String)
      options.select { |option| hashes.any? { |h| h == hash(option) } }
    end
  end
end
