require "spec"
require "../src/crwa"

private def key_bytes(chat = "c@g.us", id = "ID1", from_me = false, participant : String? = "p@s.whatsapp.net") : Bytes
  k = Crwa::ArmBuilder.new
  k.string_field(1, chat)
  k.bool_field(2, from_me)
  k.string_field(3, id)
  participant.try { |p| k.string_field(4, p) }
  k.to_slice
end

describe Crwa::Rich do
  it "wraps a message as view once" do
    inner = Crwa::ArmBuilder.new
    inner.string_field(1, "x")
    outer = Crwa::Arm.decode(Crwa::Rich.view_once(inner.to_slice))
    Crwa::Arm.decode(outer[37])[1].should eq inner.to_slice
  end

  it "builds a link preview" do
    msg = Crwa::Arm.decode(Crwa::Rich.link_preview("see https://a.b", "https://a.b", "Title", "Desc", Bytes[1_u8, 2_u8]))
    ext = Crwa::Arm.decode(msg[6])
    String.new(ext[1]).should eq "see https://a.b"
    String.new(ext[2]).should eq "https://a.b"
    String.new(ext[4]).should eq "https://a.b"
    String.new(ext[5]).should eq "Desc"
    String.new(ext[6]).should eq "Title"
    ext[16].should eq Bytes[1_u8, 2_u8]
    expect_raises(ArgumentError) { Crwa::Rich.link_preview("", "https://a.b", "T") }
  end

  it "builds pin and unpin messages" do
    msg = Crwa::Arm.fields(Crwa::Rich.pin(key_bytes, true, 86_400, 1000_i64))
    pin = Crwa::Arm.fields(msg[63].as(Bytes))
    pin[2].should eq 1_u64
    pin[3].should eq 1000_u64
    Crwa::Arm.fields(msg[35].as(Bytes))[5].should eq 86_400_u64

    off = Crwa::Arm.fields(Crwa::Rich.pin(key_bytes, false))
    Crwa::Arm.fields(off[63].as(Bytes))[2].should eq 2_u64
    expect_raises(ArgumentError) { Crwa::Rich.pin(key_bytes, true, 0) }
  end

  it "builds a contacts array" do
    outer = Crwa::Pb.parse(Crwa::Rich.contacts("Two", [{"Ana", "595981000001"}, {"Bob", "+595 981 000002"}]))
    outer.map(&.number).should eq [13]
    list = outer[0].message
    list.find { |f| f.number == 1 }.try(&.string).should eq "Two"
    people = list.select { |f| f.number == 2 }
    people.size.should eq 2
    people[0].message.find { |f| f.number == 16 }.not_nil!.string.should contain "waid=595981000001"
    people[1].message.find { |f| f.number == 16 }.not_nil!.string.should contain "waid=595981000002"
    expect_raises(ArgumentError) { Crwa::Rich.contacts("x", [] of Tuple(String, String)) }
  end

  it "builds a group invite" do
    msg = Crwa::Arm.decode(Crwa::Rich.group_invite("1@g.us", "CODE", "My group", "join"))
    inv = Crwa::Arm.decode(msg[28])
    String.new(inv[1]).should eq "1@g.us"
    String.new(inv[2]).should eq "CODE"
    String.new(inv[4]).should eq "My group"
    String.new(inv[6]).should eq "join"
    expect_raises(ArgumentError) { Crwa::Rich.group_invite("1@s.whatsapp.net", "C", "n") }
  end

  it "reads a message key" do
    key = Crwa::Rich.read_key(key_bytes("c@g.us", "ID9", true, "p@s.whatsapp.net"))
    key.chat.should eq "c@g.us"
    key.id.should eq "ID9"
    key.from_me.should be_true
    key.participant.should eq "p@s.whatsapp.net"
    Crwa::Rich.read_key(key_bytes(participant: nil)).participant.should be_nil
  end

  it "reads a reaction" do
    r = Crwa::ArmBuilder.new
    r.message_field(1, key_bytes)
    r.string_field(2, "🔥")
    key, emoji = Crwa::Rich.reaction(r.to_slice).not_nil!
    key.id.should eq "ID1"
    emoji.should eq "🔥"
    Crwa::Rich.reaction(Bytes.empty).should be_nil
  end

  it "reads revokes and edits" do
    revoke = Crwa::ArmBuilder.new
    revoke.message_field(1, key_bytes)
    revoke.varint_field(2, 0)
    found = Crwa::Rich.protocol(revoke.to_slice).not_nil!
    found.kind.should eq :revoke
    found.key.id.should eq "ID1"

    inner = Crwa::ArmBuilder.new
    inner.string_field(1, "new text")
    edit = Crwa::ArmBuilder.new
    edit.message_field(1, key_bytes)
    edit.varint_field(2, 14)
    edit.message_field(14, inner.to_slice)
    found = Crwa::Rich.protocol(edit.to_slice).not_nil!
    found.kind.should eq :edit
    found.text.should eq "new text"

    ephemeral = Crwa::ArmBuilder.new
    ephemeral.varint_field(2, 3)
    Crwa::Rich.protocol(ephemeral.to_slice).should be_nil
  end
end
