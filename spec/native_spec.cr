require "spec"
require "../src/crwa"

private def params(button : Crwa::NativeButton) : JSON::Any
  JSON.parse(button.params)
end

private def field(list : Array(Crwa::PbField), number : Int32) : Crwa::PbField
  list.find { |f| f.number == number }.not_nil!
end

describe Crwa::Native do
  it "builds the params of each button style" do
    reply = Crwa::Native.quick_reply("Hi", "id1")
    reply.name.should eq "quick_reply"
    params(reply)["id"].as_s.should eq "id1"

    link = Crwa::Native.url("Open", "https://a.b")
    link.name.should eq "cta_url"
    params(link)["url"].as_s.should eq "https://a.b"

    copy = Crwa::Native.copy("Copy", "ABC123")
    copy.name.should eq "cta_copy"
    params(copy)["copy_code"].as_s.should eq "ABC123"

    call = Crwa::Native.phone("Call", "+595981000000")
    call.name.should eq "cta_call"
    params(call)["phone_number"].as_s.should eq "+595981000000"

    Crwa::Native.location.name.should eq "send_location"
    params(Crwa::Native.location("Where?"))["display_text"].as_s.should eq "Where?"
  end

  it "builds a list button" do
    sections = [Crwa::ListSection.new("Drinks", [Crwa::ListRow.new("tea", "Tea")])]
    list = Crwa::Native.select("Open", sections)
    list.name.should eq "single_select"
    params(list)["sections"][0]["rows"].as_a.size.should eq 1
    expect_raises(ArgumentError) { Crwa::Native.select("Open", [] of Crwa::ListSection) }
  end

  it "builds a message with mixed buttons" do
    buttons = [Crwa::Native.quick_reply("Yes", "yes"), Crwa::Native.url("Docs", "https://a.b"), Crwa::Native.copy("Code", "X")]
    outer = Crwa::Pb.parse(Crwa::Native.message("Pick", buttons, "foot"))
    outer.map(&.number).should eq [45]
    body = outer[0].message
    field(field(body, 2).message, 1).string.should eq "Pick"
    field(field(body, 3).message, 1).string.should eq "foot"
    native = field(body, 6).message
    native.select { |f| f.number == 1 }.size.should eq 3
    names = native.select { |f| f.number == 1 }.map { |f| field(f.message, 1).string }
    names.should eq ["quick_reply", "cta_url", "cta_copy"]
    body.any? { |f| f.number == 1 }.should be_false
  end

  it "adds a title, an image header and a context" do
    image = Bytes[1_u8, 2_u8]
    context = Crwa::Cards.channel_context("1@newsletter", "Chan")
    message = Crwa::Native.message("t", [Crwa::Native.location], nil, "Title", image, context)
    body = Crwa::Pb.parse(message)[0].message
    head = field(body, 1).message
    field(head, 1).string.should eq "Title"
    head.any? { |f| f.number == 4 }.should be_true
    head.any? { |f| f.number == 5 }.should be_true
    body.any? { |f| f.number == 15 }.should be_true
  end

  it "rejects bad input" do
    one = [Crwa::Native.location]
    expect_raises(ArgumentError) { Crwa::Native.message("", one) }
    expect_raises(ArgumentError) { Crwa::Native.message("x", [] of Crwa::NativeButton) }
    expect_raises(ArgumentError) { Crwa::Native.message("x", Array.new(11) { Crwa::Native.location }) }
    expect_raises(ArgumentError) { Crwa::Native.quick_reply("", "id") }
    expect_raises(ArgumentError) { Crwa::Native.url("Open", "") }
  end

  it "builds a carousel" do
    cards = [
      Crwa::CarouselCard.new("One", [Crwa::Native.url("Open", "https://a.b")], "f1", "Card 1", Bytes[1_u8]),
      Crwa::CarouselCard.new("Two", [Crwa::Native.copy("Copy", "X")]),
    ]
    outer = Crwa::Pb.parse(Crwa::Native.carousel("Look", cards, "foot"))
    outer.map(&.number).should eq [45]
    body = outer[0].message
    field(field(body, 2).message, 1).string.should eq "Look"
    carousel = field(body, 7).message
    list = carousel.select { |f| f.number == 1 }
    list.size.should eq 2
    field(field(list[0].message, 2).message, 1).string.should eq "One"
    list[0].message.any? { |f| f.number == 6 }.should be_true
    field(carousel, 2).int.should eq 1
    expect_raises(ArgumentError) { Crwa::Native.carousel("x", [] of Crwa::CarouselCard) }
    expect_raises(ArgumentError) { Crwa::Native.carousel("", cards) }
  end
end
