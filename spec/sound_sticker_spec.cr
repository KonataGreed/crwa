require "spec"
require "../src/crwa"

describe Crwa::SoundSticker do
  it "wraps the sticker and its audio like WhatsApp does" do
    image = Crwa::Uploaded.new("https://x/img", "/v/img", Bytes[1_u8], Bytes[2_u8], Bytes[3_u8], 100)
    sound = Crwa::Uploaded.new("https://x/snd", "/v/snd", Bytes[4_u8], Bytes[5_u8], Bytes[6_u8], 50)

    message = Crwa::Arm.decode(Crwa::SoundSticker.message(image, sound, 7, true, true))
    message.has_key?(26).should be_true
    message.has_key?(134).should be_true

    plain = Crwa::Arm.decode(message[26])
    plain.has_key?(26).should be_false
    String.new(plain[1]).should eq "https://x/img"

    wrapped = Crwa::Arm.decode(Crwa::Arm.decode(message[134])[1])
    sticker_raw = wrapped[26]
    sticker = Crwa::Arm.decode(sticker_raw)
    String.new(sticker[1]).should eq "https://x/img"
    String.new(sticker[5]).should eq "image/webp"
    String.new(sticker[8]).should eq "/v/img"
    sticker[2].should eq Bytes[2_u8]
    sticker[3].should eq Bytes[3_u8]
    sticker[4].should eq Bytes[1_u8]

    numbers = Crwa::Arm.fields(sticker_raw)
    Crwa::Arm.uint(numbers, 6).should eq 512_u64
    Crwa::Arm.uint(numbers, 7).should eq 512_u64
    Crwa::Arm.uint(numbers, 9).should eq 100_u64
    Crwa::Arm.uint(numbers, 13).should eq 1_u64

    audio_raw = sticker[26]
    audio = Crwa::Arm.decode(audio_raw)
    String.new(audio[1]).should eq "https://x/snd"
    String.new(audio[2]).should eq "audio/ogg; codecs=opus"
    String.new(audio[9]).should eq "/v/snd"
    audio[7].should eq Bytes[4_u8]
    audio[3].should eq Bytes[5_u8]
    audio[8].should eq Bytes[6_u8]

    audio_numbers = Crwa::Arm.fields(audio_raw)
    Crwa::Arm.uint(audio_numbers, 4).should eq 50_u64
    Crwa::Arm.uint(audio_numbers, 5).should eq 7_u64
    Crwa::Arm.uint(audio_numbers, 6).should eq 0_u64
  end

  it "can leave out the plain copy" do
    image = Crwa::Uploaded.new("u", "p", Bytes[1_u8], Bytes[2_u8], Bytes[3_u8], 1)
    sound = Crwa::Uploaded.new("u", "p", Bytes[1_u8], Bytes[2_u8], Bytes[3_u8], 1)
    message = Crwa::Arm.decode(Crwa::SoundSticker.message(image, sound, 1, false, false))
    message.has_key?(26).should be_false
    message.has_key?(134).should be_true
  end
end
