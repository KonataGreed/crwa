require "spec"
require "../src/crwa"

private def message(kind : Symbol = :text, text : String = "hi", chat : String = "595@s.whatsapp.net",
                    media : Crwa::Media? = nil, quoted : Crwa::Quote? = nil) : Crwa::Message
  Crwa::Message.new("1", chat, "595@s.whatsapp.net", false, false, text, media, Time.utc, nil, quoted, kind)
end

describe Crwa::Message do
  it "tells the kind" do
    message(:image).image?.should be_true
    message(:image).video?.should be_false
    message(:video).video?.should be_true
    message(:audio).audio?.should be_true
    message(:sticker).sticker?.should be_true
    message(:document).document?.should be_true
    message(:location).location?.should be_true
    message(:live_location).location?.should be_true
    message(:contact).contact?.should be_true
    message(:poll).poll?.should be_true
    message.image?.should be_false
  end

  it "reads voice notes and gifs from the media" do
    voice = Crwa::Media.new(:audio, "audio/ogg", Bytes.new(32), "/x", nil, "", true)
    gif = Crwa::Media.new(:video, "video/mp4", Bytes.new(32), "/x", nil, "", true)
    plain = Crwa::Media.new(:audio, "audio/mpeg", Bytes.new(32), "/x", nil)
    message(:audio, "", media: voice).voice?.should be_true
    message(:video, "", media: gif).gif?.should be_true
    message(:audio, "", media: plain).voice?.should be_false
    message.voice?.should be_false
    message.gif?.should be_false
  end

  it "tells the chat" do
    message.private?.should be_true
    message(chat: "123@lid").private?.should be_true
    message(chat: "120363@g.us").private?.should be_false
    message(chat: "status@broadcast").private?.should be_false
  end

  it "reads the text" do
    message(text: "  ").text?.should be_false
    message(text: "").text?.should be_false
    message(text: "hello").text?.should be_true
    message(text: "see https://a.b and http://c.d.").urls.should eq ["https://a.b", "http://c.d"]
    message(text: "one  two\tthree").words.should eq ["one", "two", "three"]
    message(text: "").words.should be_empty
  end

  it "checks mentions and replies" do
    message(text: "hey @595981000000 look").mentions?("595981000000@s.whatsapp.net").should be_true
    message(text: "hey @595981000000 look").mentions?("111@s.whatsapp.net").should be_false
    message(text: "no mention").mentions?("595981000000@s.whatsapp.net").should be_false

    quote = Crwa::Quote.new("Q1", "777:4@s.whatsapp.net", "old", nil)
    reply = message(quoted: quote)
    reply.quoted?.should be_true
    reply.reply_to?("777@s.whatsapp.net").should be_true
    reply.reply_to?("888@s.whatsapp.net").should be_false
    message.quoted?.should be_false
    message.reply_to?("777@s.whatsapp.net").should be_false
  end
end
