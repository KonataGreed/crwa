require "spec"
require "../src/crwa/messages/outgoing"

describe Crwa::Outgoing do
  it "reads plain text as text" do
    Crwa::Outgoing.kind!("hola").should eq :text
    Crwa::Outgoing.kind!("hola", mentions: ["595981000000"]).should eq :text
    Crwa::Outgoing.kind!("hola", quoted: "msg").should eq :text
  end

  it "reads one content key as its kind" do
    Crwa::Outgoing.kind!(nil, image: "a.jpg").should eq :image
    Crwa::Outgoing.kind!("caption", image: "a.jpg").should eq :image
    Crwa::Outgoing.kind!(nil, video: "a.mp4", gif: true).should eq :video
    Crwa::Outgoing.kind!(nil, audio: "a.ogg", voice: true).should eq :audio
    Crwa::Outgoing.kind!(nil, document: "a.pdf").should eq :document
    Crwa::Outgoing.kind!(nil, sticker: "s.webp").should eq :sticker
    Crwa::Outgoing.kind!(nil, location: {-25.28, -57.63}, name: "Asuncion").should eq :location
    Crwa::Outgoing.kind!(nil, contact: "595981000000", name: "Ana").should eq :contact
    Crwa::Outgoing.kind!(nil, poll: "Pizza?", choices: ["Yes", "No"]).should eq :poll
    Crwa::Outgoing.kind!("Pick", buttons: {"ping" => "Ping"}).should eq :buttons
    Crwa::Outgoing.kind!("Pick", title: "Menu", button: "Open", list: ["x"]).should eq :list
    Crwa::Outgoing.kind!(nil, react: "🔥", on: "msg").should eq :react
    Crwa::Outgoing.kind!("new text", edit: "msg").should eq :edit
    Crwa::Outgoing.kind!(nil, delete: "msg").should eq :delete
    Crwa::Outgoing.kind!("Pick", native: ["x"]).should eq :native
    Crwa::Outgoing.kind!("Look", carousel: ["x"]).should eq :carousel
    Crwa::Outgoing.kind!(nil, pin: "msg").should eq :pin
    Crwa::Outgoing.kind!(nil, pin: "msg", duration: 86_400).should eq :pin
    Crwa::Outgoing.kind!(nil, unpin: "msg").should eq :unpin
  end

  it "refuses an empty send" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil) }
  end

  it "refuses two content keys in one send" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, image: "a.jpg", video: "b.mp4") }
  end

  it "refuses text on kinds that take no caption" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", audio: "a.ogg") }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", sticker: "s.webp") }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", location: {1.0, 2.0}) }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", react: "🔥", on: "msg") }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", delete: "msg") }
  end

  it "needs text for buttons, lists and edits" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, buttons: {"a" => "A"}) }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, title: "t", button: "b", list: ["x"]) }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, edit: "msg") }
  end

  it "needs its companion keys" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, contact: "595981000000") }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, poll: "Pizza?") }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("Pick", list: ["x"], button: "b") }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, react: "🔥") }
  end

  it "checks the shape of a location" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, location: "Asuncion") }
  end

  it "keeps quoted and mentions for plain text only" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", image: "a.jpg", mentions: ["1"]) }
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!(nil, image: "a.jpg", quoted: "msg") }
  end
end

describe "Crwa::Outgoing forward" do
  it "reads forward as its own kind" do
    Crwa::Outgoing.kind!(nil, forward: "msg").should eq :forward
  end

  it "refuses text with forward" do
    expect_raises(ArgumentError) { Crwa::Outgoing.kind!("hi", forward: "msg") }
  end
end
