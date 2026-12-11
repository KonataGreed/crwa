require "spec"
require "../src/crwa/cr"

describe Crwa::CR do
  it "normalizes phone numbers and JIDs" do
    cr.jid("+595 981-234567").should eq "595981234567@s.whatsapp.net"
    cr.jid("123@g.us").should eq "123@g.us"
    expect_raises(ArgumentError) { cr.jid("abc") }
    cr.jids(["1", "2@lid"]).should eq ["1@s.whatsapp.net", "2@lid"]
  end

  it "takes JIDs apart" do
    cr.user("595981:12@s.whatsapp.net").should eq "595981"
    cr.device("595981:12@s.whatsapp.net").should eq 12
    cr.device("595981@s.whatsapp.net").should eq 0
    cr.bare("595981:12@s.whatsapp.net").should eq "595981@s.whatsapp.net"
    cr.phone("595981:12@s.whatsapp.net").should eq "595981"
    cr.group?("1@g.us").should be_true
    cr.group?("1@s.whatsapp.net").should be_false
    cr.same_user?("1:2@s.whatsapp.net", "1@lid").should be_true
    cr.valid_phone?("595981234567").should be_true
    cr.valid_phone?("123").should be_false
  end

  it "formats text" do
    cr.bold("a").should eq "*a*"
    cr.italic("a").should eq "_a_"
    cr.strike("a").should eq "~a~"
    cr.mono("a").should eq "```a```"
    cr.code("a").should eq "`a`"
    cr.quote("a\nb").should eq "> a\n> b"
    cr.numbered(["x", "y"]).should eq "1. x\n2. y"
    cr.bullets(["x"]).should eq "• x"
    cr.pairs({"k" => "v"}).should eq "*k*: v"
    cr.mention("595981:3@s.whatsapp.net").should eq "@595981"
    cr.mentioned_jids("hi @595981 and @595981 and @12").should eq ["595981@s.whatsapp.net"]
  end

  it "truncates and splits long text" do
    cr.truncate("abcdefghij", 6).should eq "abc..."
    cr.truncate("abc", 6).should eq "abc"
    cr.chunk("a b c d e f", 5).should eq ["a b c", "d e f"]
    cr.chunk("xxxxxxxxxx", 4).should eq ["xxxx", "xxxx", "xx"]
    cr.chunk("", 4).should eq [] of String
  end

  it "parses commands" do
    cr.parse_command("!Echo a \"b c\" d").should eq({"echo", ["a", "b c", "d"]})
    cr.parse_command("hello").should be_nil
    cr.parse_command("!").should be_nil
    cr.parse_command("/x 1", "/").should eq({"x", ["1"]})
    cr.urls("see https://a.io/x. and http://b.io").should eq ["https://a.io/x", "http://b.io"]
  end

  it "formats sizes and durations" do
    cr.human_size(512).should eq "512 B"
    cr.human_size(1536).should eq "1.5 KB"
    cr.human_duration(3725.seconds).should eq "1h 2m 5s"
    cr.human_duration(0.seconds).should eq "0s"
  end

  it "handles files" do
    cr.mime_for("a.PDF").should eq "application/pdf"
    cr.mime_for("a.unknown").should eq "application/octet-stream"
    cr.extension_for("audio/ogg; codecs=opus").should eq "ogg"
    cr.extension_for("image/jpeg").should eq "jpg"
    cr.safe_filename("../../etc/passwd").should eq "passwd"
    cr.safe_filename("..hidden").should eq "hidden"
    cr.safe_filename("").should eq "file"
  end

  it "retries and recovers" do
    tries = 0
    result = cr.with_retry(3, 1.millisecond) do
      tries += 1
      raise "fail" if tries < 3
      "ok"
    end
    result.should eq "ok"
    tries.should eq 3
    expect_raises(Exception) { cr.with_retry(2, 1.millisecond) { raise "always" } }
    cr.safe("fallback") { raise "x" }.should eq "fallback"
  end

  it "applies cooldowns" do
    c = cr.cooldown(100.milliseconds)
    c.ready?("u").should be_true
    c.ready?("u").should be_false
    c.ready?("other").should be_true
    c.left("u").should be > Time::Span.zero
    sleep 150.milliseconds
    c.ready?("u").should be_true
  end
end
