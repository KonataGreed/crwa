module Crwa
  class Client
    STATUS = "status@broadcast"

    property statuses : Bool = false

    private def status_audience(recipients : Array(String)) : Array(String)
      list = CR.jids(recipients).map { |jid| CR.bare(jid) }
      list << CR.bare(@jid)
      list.uniq
    end

    def send_status_text(text : String, recipients : Array(String), background : String? = nil, font : Int32 = 0) : String
      argb = background.try { |color| Rich.argb(color) }
      send_message(STATUS, Rich.status_text(text, argb, font), "text", nil, {} of String => String,
        [] of WANode, status_audience(recipients))
    end

    def send_status_media(path : String, recipients : Array(String), caption : String? = nil) : String
      mime = CR.mime_for(path)
      kind = kind_of(mime)
      raise ArgumentError.new("a status takes an image or a video") unless kind == :image || kind == :video
      message = media_message(kind, mime, upload(kind, read_bytes(path)), caption, nil, false, false, false)
      send_message(STATUS, message, "media", media_type(kind, false, false), {} of String => String,
        [] of WANode, status_audience(recipients))
    end

    def view_status(msg : Message)
      raise ArgumentError.new("that message is not a status") unless msg.status?
      mark_read(msg)
    end
  end
end
