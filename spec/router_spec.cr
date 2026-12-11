require "spec"
require "../src/crwa"

def fake(text : String) : Crwa::Message
  Crwa::Message.new("1", "c@s.whatsapp.net", "5959:1@s.whatsapp.net", false, false, text, nil, Time.utc)
end

describe Crwa::Router do
  it "runs commands, aliases and quoted args" do
    seen = [] of String
    r = Crwa::Router.new("!")
    r.command("echo", "say") { |_, a| seen.concat(a) }
    r.handle(fake("!echo a \"b c\"")).should be_true
    r.handle(fake("!SAY d")).should be_true
    seen.should eq ["a", "b c", "d"]
    r.handle(fake("!nope")).should be_false
    r.handle(fake("plain")).should be_false
    r.commands.should eq ["echo", "say"]
  end

  it "guards and falls back" do
    ran = 0
    missing = ""
    r = Crwa::Router.new("!")
    r.command("a") { |_, _| ran += 1 }
    r.before { |_, name| name != "a" }
    r.fallback { |_, name, _| missing = name }
    r.handle(fake("!a")).should be_false
    ran.should eq 0
    r.handle(fake("!zzz")).should be_false
    missing.should eq "zzz"
  end
end

describe "Crwa::Router extras" do
  it "checks, removes and lists commands" do
    r = Crwa::Router.new("!")
    r.command("ping", "p") { |_, _| }
    r.command?("PING").should be_true
    r.command?("nope").should be_false
    r.remove("p").should be_true
    r.remove("p").should be_false
    r.commands.should eq ["ping"]
    r.help.should eq "*Commands*\n• !ping"
    r.help("Menu").should eq "*Menu*\n• !ping"
  end
end

describe Crwa::Message do
  it "exposes command helpers" do
    m = fake("!ping 1 \"two words\"")
    m.command.should eq "ping"
    m.args.should eq ["1", "two words"]
    m.number.should eq "5959"
    m.media?.should be_false
    m.group?.should be_false
    fake("hello").command.should be_nil
    fake("hello").args.should eq [] of String
  end
end
