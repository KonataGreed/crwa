module Crwa
  struct Message
    def image? : Bool
      @kind == :image
    end

    def video? : Bool
      @kind == :video
    end

    def audio? : Bool
      @kind == :audio
    end

    def sticker? : Bool
      @kind == :sticker
    end

    def document? : Bool
      @kind == :document
    end

    def location? : Bool
      @kind == :location || @kind == :live_location
    end

    def contact? : Bool
      @kind == :contact
    end

    def poll? : Bool
      @kind == :poll
    end

    def voice? : Bool
      @media.try(&.voice?) || false
    end

    def gif? : Bool
      @media.try(&.gif?) || false
    end

    def private? : Bool
      CR.user?(@chat) || CR.lid?(@chat)
    end

    def text? : Bool
      !@text.strip.empty?
    end

    def quoted? : Bool
      !@quoted.nil?
    end

    def mentions?(jid : String) : Bool
      mentioned_jids.any? { |mentioned| CR.same_user?(mentioned, jid) }
    end

    def reply_to?(jid : String) : Bool
      @quoted.try { |quote| CR.same_user?(quote.sender, jid) } || false
    end

    def urls : Array(String)
      CR.urls(@text)
    end

    def words : Array(String)
      @text.split
    end
  end
end
