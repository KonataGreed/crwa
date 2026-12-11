@[Link(ldflags: "#{__DIR__}/gcm.o")]
lib CrwaGcm
  fun crwa_gcm_encrypt(key : UInt8*, iv : UInt8*, ivlen : LibC::Int, aad : UInt8*, aadlen : LibC::Int, inp : UInt8*, inlen : LibC::Int, outbuf : UInt8*, tag : UInt8*) : LibC::Int
  fun crwa_gcm_decrypt(key : UInt8*, iv : UInt8*, ivlen : LibC::Int, aad : UInt8*, aadlen : LibC::Int, inp : UInt8*, inlen : LibC::Int, tag : UInt8*, outbuf : UInt8*) : LibC::Int
end

module Crwa
  module Gcm
    TAG = 16

    # Devuelve ciphertext || tag
    def self.encrypt(key : Bytes, iv : Bytes, aad : Bytes, plain : Bytes) : Bytes
      outbuf = Bytes.new(plain.size + TAG)
      r = CrwaGcm.crwa_gcm_encrypt(key.to_unsafe, iv.to_unsafe, iv.size.to_i32,
        aad.to_unsafe, aad.size.to_i32, plain.to_unsafe, plain.size.to_i32,
        outbuf.to_unsafe, (outbuf.to_unsafe + plain.size))
      raise "gcm: encryption failed" if r < 0
      outbuf
    end

    # Recibe ciphertext || tag
    def self.decrypt(key : Bytes, iv : Bytes, aad : Bytes, data : Bytes) : Bytes
      raise "gcm: data too short" if data.size < TAG
      n = data.size - TAG
      outbuf = Bytes.new(n)
      r = CrwaGcm.crwa_gcm_decrypt(key.to_unsafe, iv.to_unsafe, iv.size.to_i32,
        aad.to_unsafe, aad.size.to_i32, data.to_unsafe, n.to_i32,
        (data.to_unsafe + n), outbuf.to_unsafe)
      raise "gcm: authentication failed" if r < 0
      outbuf
    end
  end
end
