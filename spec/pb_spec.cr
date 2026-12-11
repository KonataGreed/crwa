require "spec"
require "../src/crwa/cr"

describe Crwa::Pb do
  it "encodes varints and strings" do
    cr.pb.int(1, 150).to_slice.should eq Bytes[0x08, 0x96, 0x01]
    cr.pb.str(2, "testing").to_slice.should eq Bytes[0x12, 0x07] + "testing".to_slice
  end

  it "builds nested messages from blocks and hashes" do
    a = cr.pb { |m| m.msg(3, cr.pb.int(1, 150)) }
    a.to_slice.should eq Bytes[0x1a, 0x03, 0x08, 0x96, 0x01]
    b = cr.pb({3 => {1 => 150}})
    b.to_slice.should eq a.to_slice
  end

  it "encodes negatives, bools, doubles and repeated fields" do
    cr.pb.int(1, -1).size.should eq 11
    cr.pb.bool(1, true).to_slice.should eq Bytes[0x08, 0x01]
    cr.pb.double(1, 1.0).size.should eq 9
    cr.pb({1 => ["a", "b"]}).to_slice.should eq Bytes[0x0a, 0x01, 0x61, 0x0a, 0x01, 0x62]
    cr.pb.packed(4, [3, 270]).to_slice.should eq Bytes[0x22, 0x03, 0x03, 0x8e, 0x02]
  end

  it "reads what it wrote" do
    data = cr.pb({1 => "hi", 2 => 7, 3 => {1 => true}}).to_slice
    fields = cr.unpb(data)
    fields.size.should eq 3
    fields[0].string.should eq "hi"
    fields[1].int.should eq 7
    fields[2].message[0].bool.should be_true
    Crwa::Pb.find(fields, 2).not_nil!.uint.should eq 7
  end

  it "rejects truncated data" do
    expect_raises(Exception) { cr.unpb(Bytes[0x12, 0x07, 0x61]) }
  end
end
