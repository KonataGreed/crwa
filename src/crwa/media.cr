require "http/client"
require "random/secure"
require "./crypto/crypto"
require "./cr"

module Crwa
  # Field number of each value inside the media message (url is always 1)
  record Layout, msg : Int32, mime : Int32, sha : Int32, len : Int32, key : Int32,
    enc : Int32, path : Int32, caption : Int32? = nil, name : Int32? = nil

  LAYOUT = {
    :image    => Layout.new(3, 2, 4, 5, 8, 9, 11, caption: 3),
    :video    => Layout.new(9, 2, 3, 4, 6, 11, 13, caption: 7),
    :audio    => Layout.new(8, 2, 3, 4, 7, 8, 9),
    :document => Layout.new(7, 2, 4, 5, 7, 9, 10, caption: 20, name: 8),
    :sticker  => Layout.new(26, 5, 2, 9, 4, 3, 8),
  }

  record Encrypted, data : Bytes, key : Bytes, sha : Bytes, enc_sha : Bytes

  record Media, kind : Symbol, mimetype : String, key : Bytes,
    path : String, filename : String?, url : String = "", flag : Bool = false do
    INFO = {:image => "Image", :sticker => "Image", :video => "Video", :audio => "Audio", :document => "Document"}
    # voice note (audio), GIF (video) or animated (sticker)
    def voice?; kind == :audio && flag; end
    def gif?; kind == :video && flag; end
    def animated?; kind == :sticker && flag; end

    def self.encrypt(kind : Symbol, plain : Bytes) : Encrypted
      key = Random::Secure.random_bytes(32)
      keys = Crypto.hkdf(key, Bytes.empty, "WhatsApp #{INFO[kind]} Keys".to_slice, 112)
      body = Crypto.cbc(true, keys[16, 32], keys[0, 16], plain)
      data = body + Crypto.hmac_sha256(keys[48, 32], keys[0, 16] + body)[0, 10]
      Encrypted.new(data, key, Crypto.sha256(plain), Crypto.sha256(data))
    end

    # Downloads and decrypts the file
    def download : Bytes
      link = url.empty? ? "https://mmg.whatsapp.net#{path}" : url
      res = HTTP::Client.get(link, HTTP::Headers{"Origin" => "https://web.whatsapp.com"})
      raise "download failed: #{res.status_code}" unless res.success?
      decrypt(res.body.to_slice)
    end

    # File extension for the mimetype, without the dot
    def extension : String
      CR.extension_for(mimetype)
    end

    # Downloads into dir and returns the saved path. The name from the sender is sanitized
    def save(dir : String = ".", name : String? = nil) : String
      Dir.mkdir_p(dir)
      file = File.join(dir, CR.safe_filename(name || filename || "#{Random::Secure.hex(6)}.#{extension}"))
      File.write(file, download)
      file
    end

    private def decrypt(data : Bytes) : Bytes
      raise "file too short" if data.size <= 10
      keys = Crypto.hkdf(key, Bytes.empty, "WhatsApp #{INFO[kind]} Keys".to_slice, 112)
      body = data[0, data.size - 10]
      mac = Crypto.hmac_sha256(keys[48, 32], keys[0, 16] + body)[0, 10]
      raise "corrupt file (bad MAC)" unless mac == data[data.size - 10, 10]
      Crypto.cbc(false, keys[16, 32], keys[0, 16], body)
    end
  end
end
