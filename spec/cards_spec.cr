require "spec"
require "../src/crwa"

private def section(rows = 1) : Array(Crwa::ListSection)
  list = (1..rows).map { |i| Crwa::ListRow.new("id#{i}", "row#{i}", "text") }
  [Crwa::ListSection.new("General", list)]
end

describe Crwa::Cards do
  it "builds a channel context" do
    ctx = Crwa::Arm.decode(Crwa::Cards.channel_context("1@newsletter", "Chan"))
    news = Crwa::Arm.decode(ctx[43])
    String.new(news[1]).should eq "1@newsletter"
    String.new(news[3]).should eq "Chan"
  end

  it "wraps text with a context" do
    context = Crwa::Cards.channel_context("1@newsletter", "Chan")
    body = Crwa::Arm.decode(Crwa::Cards.text("hi", context))
    ext = Crwa::Arm.decode(body[6])
    String.new(ext[1]).should eq "hi"
    ext.has_key?(17).should be_true
    Crwa::Arm.decode(Crwa::Arm.decode(Crwa::Cards.text("hi"))[6]).has_key?(17).should be_false
  end

  it "builds a quote context" do
    ctx = Crwa::Arm.decode(Crwa::Cards.quote_context("ID1", "5@s.whatsapp.net", "quoted"))
    String.new(ctx[1]).should eq "ID1"
    String.new(ctx[2]).should eq "5@s.whatsapp.net"
    String.new(Crwa::Arm.decode(ctx[3])[1]).should eq "quoted"
  end

  it "builds a menu" do
    body = Crwa::Arm.decode(Crwa::Arm.decode(Crwa::Cards.menu("text", "foot", "Open", section))[45])
    String.new(Crwa::Arm.decode(body[2])[1]).should eq "text"
    String.new(Crwa::Arm.decode(body[3])[1]).should eq "foot"
    body.has_key?(1).should be_false
  end

  it "adds a header and a context to a menu" do
    context = Crwa::Cards.channel_context("1@newsletter", "Chan")
    message = Crwa::Cards.menu("t", "f", "Open", section, Bytes[1_u8, 2_u8], context)
    body = Crwa::Arm.decode(Crwa::Arm.decode(message)[45])
    body.has_key?(1).should be_true
    body.has_key?(15).should be_true
  end

  it "rejects empty and oversized menus" do
    expect_raises(ArgumentError) { Crwa::Cards.menu("t", "f", "Open", [] of Crwa::ListSection) }
    expect_raises(ArgumentError) { Crwa::Cards.menu("t", "f", "Open", section(11)) }
  end
end
