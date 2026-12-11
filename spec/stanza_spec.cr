require "spec"
require "../src/crwa"

describe "Crwa.message_stanza" do
  it "keeps encrypted <to> nodes inside <participants> only" do
    enc = Crwa::WANode.new("enc", {"v" => "2", "type" => "msg"}, Bytes[1_u8])
    to = Crwa::WANode.new("to", {"jid" => "1:2@lid"}, [enc])
    content = [Crwa::WANode.new("participants", content: [to])]
    node = Crwa.message_stanza({"to" => "1@lid", "type" => "text", "id" => "X"}, content, nil, [] of Crwa::WANode)
    node.content.as(Array(Crwa::WANode)).map(&.tag).should eq ["participants"]
  end

  it "appends the device identity, then the extra nodes" do
    content = [Crwa::WANode.new("participants", content: [] of Crwa::WANode)]
    extra = [Crwa::WANode.new("biz")]
    node = Crwa.message_stanza({"id" => "X"}, content, Bytes[9_u8], extra)
    kids = node.content.as(Array(Crwa::WANode))
    kids.map(&.tag).should eq ["participants", "device-identity", "biz"]
    kids[1].content.as(Bytes).should eq Bytes[9_u8]
  end

  it "does not mutate the content it was given" do
    content = [Crwa::WANode.new("participants", content: [] of Crwa::WANode)]
    Crwa.message_stanza({"id" => "X"}, content, Bytes[9_u8], [] of Crwa::WANode)
    content.size.should eq 1
  end

  it "survives an encode/decode round trip" do
    to = Crwa::WANode.new("to", {"jid" => "1:2@lid"}, [Crwa::WANode.new("enc", {"v" => "2", "type" => "msg"}, Bytes[1_u8])])
    content = [Crwa::WANode.new("participants", content: [to])]
    node = Crwa.message_stanza({"to" => "1@lid", "type" => "text", "id" => "X"}, content, nil, [] of Crwa::WANode)
    raw = Crwa.encode_node(node)
    out = Crwa.decode_node(raw[1, raw.size - 1])
    out.content.as(Array(Crwa::WANode)).map(&.tag).should eq ["participants"]
  end
end
