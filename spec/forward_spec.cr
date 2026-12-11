require "spec"
require "../src/crwa"

describe Crwa::Forward do
  it "marks forwarded text with the forwarding flags" do
    outer = Crwa::Arm.decode(Crwa::Forward.text_message("hola"))
    ext = Crwa::Arm.decode(outer[6])
    String.new(ext[1]).should eq "hola"
    ctx = Crwa::Arm.fields(ext[17])
    ctx[21].should eq 1_u64
    ctx[22].should eq 1_u64
  end

  it "refuses to forward empty text" do
    expect_raises(ArgumentError) { Crwa::Forward.text_message("") }
  end
end
