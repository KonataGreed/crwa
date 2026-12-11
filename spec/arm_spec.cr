require "spec"
require "../src/crwa/proto/arm"
require "../src/crwa/proto/builder"

describe Crwa::Arm do
  it "round-trips a bytes field" do
    b = Crwa::ArmBuilder.new
    b.string_field(1, "hello")
    String.new(Crwa::Arm.decode(b.to_slice)[1]).should eq "hello"
  end

  it "encodes varints" do
    Crwa::Arm.varint(300).should eq Bytes[0xAC_u8, 0x02_u8]
  end
end
