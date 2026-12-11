require "spec"
require "../src/crwa/cr"

describe "Crwa::CR helpers" do
  it "parses durations" do
    cr.parse_duration("90s").should eq 90.seconds
    cr.parse_duration("1h30m").should eq 5400.seconds
    cr.parse_duration("2d").should eq 172800.seconds
    cr.parse_duration(" 45 ").should eq 45.seconds
    cr.parse_duration("1H").should eq 3600.seconds
    cr.parse_duration("").should be_nil
    cr.parse_duration("abc").should be_nil
    cr.parse_duration("10x").should be_nil
    cr.parse_duration("1h 30m").should be_nil
    cr.parse_duration("99999999999999999999s").should be_nil
  end

  it "formats numbers and plurals" do
    cr.with_commas(0).should eq "0"
    cr.with_commas(999).should eq "999"
    cr.with_commas(1000).should eq "1,000"
    cr.with_commas(1234567).should eq "1,234,567"
    cr.with_commas(-1234567).should eq "-1,234,567"
    cr.plural(1, "file").should eq "1 file"
    cr.plural(3, "file").should eq "3 files"
    cr.plural(2, "person", "people").should eq "2 people"
  end

  it "draws progress bars" do
    cr.progress_bar(0.5, 10).should eq "[#####-----] 50%"
    cr.progress_bar(0.0, 4).should eq "[----] 0%"
    cr.progress_bar(1.0, 4).should eq "[####] 100%"
    cr.progress_bar(7.0, 4).should eq "[####] 100%"
    cr.progress_bar(-1.0, 4).should eq "[----] 0%"
    expect_raises(ArgumentError) { cr.progress_bar(0.5, 0) }
  end

  it "strips formatting marks" do
    cr.strip_format("*bold* _it_ ~gone~ `code`").should eq "bold it gone code"
    cr.strip_format("```mono text```").should eq "mono text"
    cr.strip_format("snake_case_name stays").should eq "snake_case_name stays"
    cr.strip_format("2 * 3 * 4").should eq "2 * 3 * 4"
    cr.strip_format("plain").should eq "plain"
  end

  it "purges finished cooldowns" do
    c = cr.cooldown(50.milliseconds)
    c.ready?("a")
    c.ready?("b")
    c.size.should eq 2
    c.purge.should eq 0
    sleep 80.milliseconds
    c.ready?("c")
    c.purge.should eq 2
    c.size.should eq 1
  end
end

describe "Crwa::CR conversion" do
  it "reads nothing from bad Ogg data" do
    cr.ogg_seconds(Bytes.empty).should eq 0
    cr.ogg_seconds(Bytes.new(40, 1_u8)).should eq 0
  end

  it "rejects missing input" do
    expect_raises(ArgumentError) { cr.to_sticker("does-not-exist.png", "result.webp") }
    expect_raises(ArgumentError) { cr.to_voice("does-not-exist.mp3", "result.ogg") }
  end

  it "adds pack and author to a WebP" do
    body = IO::Memory.new
    body.write("VP8L".to_slice)
    body.write_bytes(5_u32, IO::ByteFormat::LittleEndian)
    body.write_byte(0x2F_u8)
    body.write_bytes(63_u32 | (39_u32 << 14), IO::ByteFormat::LittleEndian)
    body.write_byte(0_u8)
    riff = IO::Memory.new
    riff.write("RIFF".to_slice)
    riff.write_bytes((body.size + 4).to_u32, IO::ByteFormat::LittleEndian)
    riff.write("WEBP".to_slice)
    riff.write(body.to_slice)

    result = cr.sticker_exif(riff.to_slice, "My pack", "Me")
    String.new(result[0, 4]).should eq "RIFF"
    String.new(result[12, 4]).should eq "VP8X"
    result[24].should eq 63_u8
    result[27].should eq 39_u8
    IO::ByteFormat::LittleEndian.decode(UInt32, result[4, 4]).to_i.should eq(result.size - 8)
    String.new(result).should contain("My pack")
    String.new(result).should contain("EXIF")
    cr.sticker_exif(Bytes[1_u8, 2_u8], "a", "b").should eq Bytes[1_u8, 2_u8]
  end

  it "converts with ffmpeg when it is installed" do
    next unless Process.find_executable("ffmpeg")
    dir = File.tempname("crwa_conv")
    Dir.mkdir_p(dir)
    begin
      image = File.join(dir, "in.png")
      tone = File.join(dir, "in.wav")
      cr.ffmpeg(["-f", "lavfi", "-i", "color=c=red:s=64x40:d=1", "-frames:v", "1", image])
      cr.ffmpeg(["-f", "lavfi", "-i", "sine=frequency=440:duration=1", tone])

      sticker = cr.to_sticker(image, File.join(dir, "s.webp"))
      head = File.read(sticker).to_slice
      String.new(head[0, 4]).should eq "RIFF"
      String.new(head[8, 4]).should eq "WEBP"

      voice = cr.to_voice(tone, File.join(dir, "v.ogg"))
      String.new(File.read(voice).to_slice[0, 4]).should eq "OggS"
      cr.ogg_seconds(File.read(voice).to_slice).should eq 1

      short = cr.to_voice(tone, File.join(dir, "short.ogg"), 1)
      cr.ogg_seconds(File.read(short).to_slice).should eq 1

      expect_raises(Exception, /ffmpeg failed/) { cr.ffmpeg(["-i", File.join(dir, "missing.xyz"), File.join(dir, "o.wav")]) }
    ensure
      Dir.glob(File.join(dir, "*")).each { |f| File.delete(f) }
      Dir.delete(dir)
    end
  end
end
