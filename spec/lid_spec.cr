require "spec"
require "../src/crwa"

describe Crwa::LidMap do
  it "learns pairs in both directions" do
    m = Crwa::LidMap.new
    m.learn("123@lid", "595@s.whatsapp.net").should be_true
    m["123@lid"].should eq "595@s.whatsapp.net"
    m["595@s.whatsapp.net"].should eq "123@lid"
  end

  it "reports no change when the pair is already known" do
    m = Crwa::LidMap.new
    m.learn("1@lid", "2@s.whatsapp.net")
    m.learn("1@lid", "2@s.whatsapp.net").should be_false
  end

  it "lists only LID keys" do
    m = Crwa::LidMap.new
    m.learn("1@lid", "2@s.whatsapp.net")
    m.lids.should eq({"1@lid" => "2@s.whatsapp.net"})
  end

  it "round-trips through disk" do
    path = "crwa_lid_spec.tmp.json"
    Crwa::Disk.write(path, {"1@lid" => "2@s.whatsapp.net", "2@s.whatsapp.net" => "1@lid"}.to_json)
    Crwa::LidMap.load(path)["1@lid"].should eq "2@s.whatsapp.net"
    File.delete(path)
  end

  it "starts empty when the file is missing" do
    Crwa::LidMap.load("/tmp/crwa_no_such_lids.json").pairs.empty?.should be_true
  end
end
