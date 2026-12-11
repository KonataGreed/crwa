require "http/client"
require "uri"

module Crwa
  record Uploaded, url : String, path : String, key : Bytes, sha : Bytes, enc_sha : Bytes, length : Int32
  record MediaConn, auth : String, hosts : Array(String), expires : Time

  class Client
    MMS = {:image => "image", :sticker => "image", :video => "video", :audio => "audio", :document => "document"}

    @media_conn : MediaConn?

    # Sends a file from disk. The type is guessed from the extension unless kind is given
    def send_file(to : String, path : String, caption : String? = nil, kind : Symbol? = nil,
                  voice : Bool = false, gif : Bool = false) : String
      send_media(to, read_bytes(path), CR.mime_for(path), caption, kind, File.basename(path), voice, gif)
    end

    def send_image(to : String, path : String, caption : String? = nil) : String
      send_file(to, path, caption, :image)
    end

    def send_video(to : String, path : String, caption : String? = nil) : String
      send_file(to, path, caption, :video)
    end

    def send_audio(to : String, path : String, voice : Bool = false) : String
      send_file(to, path, nil, :audio, voice)
    end

    def send_document(to : String, path : String, caption : String? = nil) : String
      send_file(to, path, caption, :document)
    end

    # Sends bytes already in memory. voice: audio as voice note, gif: looping video, animated: animated sticker
    def send_media(to : String, data : Bytes, mimetype : String, caption : String? = nil,
                   kind : Symbol? = nil, filename : String? = nil, voice : Bool = false,
                   gif : Bool = false, animated : Bool = false) : String
      kind ||= kind_of(mimetype)
      mime = voice && kind == :audio ? "audio/ogg; codecs=opus" : mimetype
      message = media_message(kind, mime, upload(kind, data), caption, filename, voice, gif, animated)
      send_message(to, message, "media", media_type(kind, voice, gif))
    end

    private def read_bytes(path : String) : Bytes
      File.open(path) { |f| Bytes.new(f.size).tap { |b| f.read_fully(b) } }
    end

    private def kind_of(mime : String) : Symbol
      case mime
      when .starts_with?("image/") then :image
      when .starts_with?("video/") then :video
      when .starts_with?("audio/") then :audio
      else                              :document
      end
    end

    private def media_type(kind : Symbol, voice : Bool, gif : Bool) : String
      if kind == :audio && voice
        "ptt"
      elsif kind == :video && gif
        "gif"
      else
        kind.to_s
      end
    end

    private def media_message(kind : Symbol, mime : String, up : Uploaded, caption : String?,
                              filename : String?, voice : Bool, gif : Bool, animated : Bool) : Bytes
      l = LAYOUT[kind]
      f = ArmBuilder.new
      f.string_field(1, up.url)
      f.string_field(l.mime, mime)
      f.bytes_field(l.sha, up.sha)
      f.varint_field(l.len, up.length)
      f.bytes_field(l.key, up.key)
      f.bytes_field(l.enc, up.enc_sha)
      f.string_field(l.path, up.path)
      caption.try { |c| l.caption.try { |n| f.string_field(n, c) } }
      filename.try { |c| l.name.try { |n| f.string_field(n, c) } }
      f.bool_field(6, true) if voice && kind == :audio
      f.bool_field(8, true) if gif && kind == :video
      f.bool_field(13, true) if animated && kind == :sticker

      message = ArmBuilder.new
      message.message_field(l.msg, f.to_slice)
      message.to_slice
    end

    private def media_conn : MediaConn
      if (conn = @media_conn) && conn.expires > Time.utc
        return conn
      end
      response = request("w:m", [WANode.new("media_conn")], "set")
      node = child(response, "media_conn") || raise "invalid media_conn response"
      hosts = children(node).select { |n| n.tag == "host" }.map { |h| h.attrs["hostname"] }
      @media_conn = MediaConn.new(node.attrs["auth"], hosts, Time.utc + node.attrs.fetch("ttl", "300").to_i.seconds)
    end

    private def upload(kind : Symbol, data : Bytes) : Uploaded
      enc = Media.encrypt(kind, data)
      conn = media_conn
      token = Base64.urlsafe_encode(enc.enc_sha, padding: false)
      headers = HTTP::Headers{"Origin" => "https://web.whatsapp.com", "Content-Type" => "application/octet-stream"}

      conn.hosts.each do |host|
        url = "https://#{host}/mms/#{MMS[kind]}/#{token}?auth=#{URI.encode_www_form(conn.auth)}&token=#{token}"
        res = HTTP::Client.post(url, headers, enc.data)
        next unless res.success?
        json = JSON.parse(res.body)
        return Uploaded.new(json["url"].as_s, json["direct_path"].as_s, enc.key, enc.sha, enc.enc_sha, data.size)
      rescue IO::Error
        next
      end
      @media_conn = nil
      raise "could not upload the file"
    end
  end
end
