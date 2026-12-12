require "../messages/media"
require "../messages/content"

module Crwa
  record Quote, id : String, sender : String, text : String, media : Media? do
    def number : String
      CR.phone(sender)
    end
  end

  struct Message
    getter id : String, chat : String, sender : String, text : String
    getter time : Time, media : Media?
    getter button : String?
    getter quoted : Quote?
    getter kind : Symbol, location : Location?, contacts : Array(Contact), poll : Poll?
    getter? from_me : Bool, self_chat : Bool, view_once : Bool

    def initialize(@id, @chat, @sender, @from_me, @self_chat, @text, @media, @time, @button : String? = nil,
                   @quoted : Quote? = nil, @kind : Symbol = :text, @location : Location? = nil,
                   @contacts : Array(Contact) = [] of Contact, @poll : Poll? = nil, @view_once : Bool = false)
    end

    def group? : Bool
      @chat.ends_with?("@g.us")
    end

    def status? : Bool
      @chat == "status@broadcast"
    end
  end

  record Receipt, ids : Array(String), chat : String, sender : String, type : String
  record Presence, jid : String, online : Bool, last_seen : Time?
  record ChatState, chat : String, sender : String, state : String

  class Client
    @on_message : (Message ->)?
    @on_receipt : (Receipt ->)?
    @on_presence : (Presence ->)?
    @on_chat_state : (ChatState ->)?
    @presences = {} of String => Presence

    def on_message(&block : Message ->)
      @on_message = block
    end

    def on_receipt(&block : Receipt ->)
      @on_receipt = block
    end

    def on_presence(&block : Presence ->)
      @on_presence = block
    end

    def on_chat_state(&block : ChatState ->)
      @on_chat_state = block
    end

    private def emit_receipt(node : WANode)
      ids = [node.attrs["id"]]
      if list = child(node, "list")
        children(list).each { |item| ids << item.attrs["id"] }
      end
      from = node.attrs["from"]
      sender = node.attrs["participant"]? || from
      dispatch("on_receipt") { @on_receipt.try &.call(Receipt.new(ids, from, sender, node.attrs["type"]? || "delivered")) }
    end

    private def emit_presence(node : WANode)
      seen = node.attrs["last"]?.try(&.to_i64?).try { |t| Time.unix(t) }
      presence = Presence.new(node.attrs["from"], node.attrs["type"]? != "unavailable", seen)
      @presences[CR.bare(presence.jid)] = presence
      dispatch("on_presence") { @on_presence.try &.call(presence) }
    end

    private def emit_chat_state(node : WANode)
      state = children(node).first?.try(&.tag) || return
      from = node.attrs["from"]
      dispatch("on_chat_state") { @on_chat_state.try &.call(ChatState.new(from, node.attrs["participant"]? || from, state)) }
    end
  end
end
