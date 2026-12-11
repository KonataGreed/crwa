require "spec"
require "../src/crwa/crypto/gcm"

describe Crwa::Gcm do
  it "matches the NIST vector with an empty message" do
    Crwa::Gcm.encrypt(Bytes.new(32), Bytes.new(12), Bytes.empty, Bytes.empty).hexstring.should eq "530f8afbc74536b9a963b4f1c4cb738b"
  end

  it "matches the NIST vector with one block" do
    sealed = Crwa::Gcm.encrypt(Bytes.new(32), Bytes.new(12), Bytes.empty, Bytes.new(16))
    sealed.hexstring.should eq "cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919"
  end

  it "matches a vector with extra data and a partial block" do
    key = Bytes.new(32) { |i| i.to_u8 }
    iv = Bytes.new(12) { |i| (100 + i).to_u8 }
    sealed = Crwa::Gcm.encrypt(key, iv, "header-bytes".to_slice, "hello gcm world, 40 bytes of plain text!!".to_slice)
    sealed.hexstring.should eq "207eb20a16c931fd53422887a8090ed162f6362ae9158717d4f1c32edbd3c929fd8760b4296aef25dce4fe50a3283acd6f8c45ab46e41d091b"
    String.new(Crwa::Gcm.decrypt(key, iv, "header-bytes".to_slice, sealed)).should eq "hello gcm world, 40 bytes of plain text!!"
  end

  it "rejects tampered data" do
    key = Bytes.new(32, 7_u8)
    iv = Bytes.new(12, 1_u8)
    sealed = Crwa::Gcm.encrypt(key, iv, Bytes.empty, "secret".to_slice)
    sealed[0] = sealed[0] ^ 1_u8
    expect_raises(Exception, "authentication failed") { Crwa::Gcm.decrypt(key, iv, Bytes.empty, sealed) }
    expect_raises(Exception, "too short") { Crwa::Gcm.decrypt(key, iv, Bytes.empty, Bytes.new(3)) }
  end
end
