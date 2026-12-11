require "spec"
require "openssl"
require "../src/crwa/utils/qr"

describe Crwa::QR do
  it "builds the version 1 matrix" do
    flat = Crwa::QR.matrix("HELLO").map { |row| row.map { |c| c ? '1' : '0' }.join }.join
    flat.should eq "111111101011101111111100000100011001000001101110101101001011101101110101100101011101101110101001001011101100000100111101000001111111101010101111111000000000001100000000111100101111110011101110101011001111001100001011100001000000011110101001101001111010100111101000100100101000000001001001000101111111100001100100000100000100110000111110101110100010111111011101110101101001011110101110101000101100100100000101000010110001111111101100010100000"
  end

  it "picks a bigger version for longer text" do
    grid = Crwa::QR.matrix("crwa pairing test 0123456789")
    grid.size.should eq 25
    flat = grid.map { |row| row.map { |c| c ? '1' : '0' }.join }.join
    OpenSSL::Digest.new("MD5").update(flat).final.hexstring.should eq "95d6d190249bec34b38a99010077e437"
  end

  it "handles the size of a pairing code" do
    text = "2@" + "A" * 150
    Crwa::QR.matrix(text).size.should eq 45
  end

  it "rejects text that does not fit" do
    expect_raises(Exception) { Crwa::QR.matrix("x" * 900) }
  end

  it "renders terminal lines" do
    lines = Crwa::QR.render("HELLO").lines
    lines.size.should eq 13
    lines.first.should start_with("\e[47;30m")
  end
end
