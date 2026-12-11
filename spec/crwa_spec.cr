require "spec"
require "../src/crwa"

describe "crwa" do
  it "verifies RFC 8032 ed25519 vectors" do
    pub1 = "d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a".hexbytes
    sig1 = "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b".hexbytes
    Crwa::Ed25519.verify(pub1, Bytes.empty, sig1).should be_true
    Crwa::Ed25519.verify(pub1, "x".to_slice, sig1).should be_false
    pub2 = "3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c".hexbytes
    sig2 = "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00".hexbytes
    Crwa::Ed25519.verify(pub2, Bytes[0x72_u8], sig2).should be_true
  end

  it "round-trips binary nodes" do
    node = Crwa::WANode.new("iq",
      {"to" => "s.whatsapp.net", "type" => "get", "id" => "abc123", "jid" => "15551234567@s.whatsapp.net"},
      [Crwa::WANode.new("ping"), Crwa::WANode.new("enc", {"v" => "2", "type" => "msg"}, Bytes[1_u8, 2_u8, 3_u8])])
    raw = Crwa.encode_node(node)
    out = Crwa.decode_node(raw[1, raw.size - 1])
    out.tag.should eq "iq"
    out.attrs.should eq node.attrs
    kids = out.content.as(Array(Crwa::WANode))
    kids[0].tag.should eq "ping"
    kids[1].content.as(Bytes).should eq Bytes[1_u8, 2_u8, 3_u8]
  end

  it "round-trips AES-GCM and rejects tampering" do
    key = Bytes.new(32, 7_u8)
    iv = Bytes.new(12, 1_u8)
    ct = Crwa::Gcm.encrypt(key, iv, Bytes.empty, "hello".to_slice)
    String.new(Crwa::Gcm.decrypt(key, iv, Bytes.empty, ct)).should eq "hello"
    ct[0] = ct[0] ^ 1_u8
    expect_raises(Exception) { Crwa::Gcm.decrypt(key, iv, Bytes.empty, ct) }
  end

  it "routes commands" do
    hit = ""
    r = Crwa::Router.new("!")
    r.command("echo") { |_, a| hit = a.join(",") }
    msg = Crwa::Message.new("1", "c@s.whatsapp.net", "s@s.whatsapp.net", false, false, "!echo a b", nil, Time.utc)
    r.handle(msg).should be_true
    hit.should eq "a,b"
  end

  it "throttles sends" do
    t = Crwa::Throttle.new(200.milliseconds)
    t.wait
    start = Time.instant
    t.wait
    (Time.instant - start).should be >= 150.milliseconds
  end
end
