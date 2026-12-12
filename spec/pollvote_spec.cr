require "spec"
require "../src/crwa"

describe Crwa::PollCrypto do
  secret = Bytes.new(32) { |i| (i + 1).to_u8 }
  iv = Bytes.new(12) { |i| (i + 40).to_u8 }
  options = ["Yes", "No", "Maybe"]

  it "round trips a vote" do
    hashes = [Crwa::PollCrypto.hash("Yes"), Crwa::PollCrypto.hash("Maybe")]
    sealed = Crwa::PollCrypto.encrypt(secret, "POLL1", "1@s.whatsapp.net", "2@s.whatsapp.net", hashes, iv)
    opened = Crwa::PollCrypto.decrypt(secret, "POLL1", "1@s.whatsapp.net", "2@s.whatsapp.net", sealed, iv)
    opened.should eq hashes
    Crwa::PollCrypto.names(opened, options).should eq ["Yes", "Maybe"]
  end

  it "reads an empty vote as no options" do
    sealed = Crwa::PollCrypto.encrypt(secret, "POLL1", "1@s.whatsapp.net", "2@s.whatsapp.net", [] of Bytes, iv)
    Crwa::PollCrypto.decrypt(secret, "POLL1", "1@s.whatsapp.net", "2@s.whatsapp.net", sealed, iv).should be_empty
  end

  it "fails with the wrong voter, creator, poll or secret" do
    sealed = Crwa::PollCrypto.encrypt(secret, "POLL1", "1@s.whatsapp.net", "2@s.whatsapp.net", [Crwa::PollCrypto.hash("No")], iv)
    expect_raises(Exception) { Crwa::PollCrypto.decrypt(secret, "POLL1", "1@s.whatsapp.net", "3@s.whatsapp.net", sealed, iv) }
    expect_raises(Exception) { Crwa::PollCrypto.decrypt(secret, "POLL1", "9@s.whatsapp.net", "2@s.whatsapp.net", sealed, iv) }
    expect_raises(Exception) { Crwa::PollCrypto.decrypt(secret, "POLL2", "1@s.whatsapp.net", "2@s.whatsapp.net", sealed, iv) }
    expect_raises(Exception) { Crwa::PollCrypto.decrypt(Bytes.new(32), "POLL1", "1@s.whatsapp.net", "2@s.whatsapp.net", sealed, iv) }
  end

  it "derives a 32 byte key that depends on every input" do
    a = Crwa::PollCrypto.key(secret, "P", "c", "v")
    a.size.should eq 32
    Crwa::PollCrypto.key(secret, "P", "c", "w").should_not eq a
    Crwa::PollCrypto.key(secret, "Q", "c", "v").should_not eq a
  end
end

describe Crwa::Rich do
  it "reads colors" do
    Crwa::Rich.argb("#FF8800").should eq 0xFFFF8800_u32
    Crwa::Rich.argb("00ff00").should eq 0xFF00FF00_u32
    expect_raises(ArgumentError) { Crwa::Rich.argb("red") }
    expect_raises(ArgumentError) { Crwa::Rich.argb("#12345") }
  end

  it "builds a text status" do
    msg = Crwa::Pb.parse(Crwa::Rich.status_text("hello", 0xFF112233_u32, 2))
    msg.map(&.number).should eq [6]
    ext = msg[0].message
    ext.find { |f| f.number == 1 }.not_nil!.string.should eq "hello"
    ext.find { |f| f.number == 8 }.not_nil!.uint.should eq 0xFF112233_u64
    ext.find { |f| f.number == 9 }.not_nil!.int.should eq 2
    plain = Crwa::Pb.parse(Crwa::Rich.status_text("hi"))[0].message
    plain.any? { |f| f.number == 8 }.should be_false
    expect_raises(ArgumentError) { Crwa::Rich.status_text("") }
  end

  it "knows a status message" do
    status = Crwa::Message.new("1", "status@broadcast", "5@s.whatsapp.net", false, false, "hi", nil, Time.utc)
    status.status?.should be_true
    Crwa::Message.new("1", "c@s.whatsapp.net", "5@s.whatsapp.net", false, false, "hi", nil, Time.utc).status?.should be_false
  end
end
