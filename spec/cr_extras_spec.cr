require "spec"
require "../src/crwa"

describe Crwa::CR do
  it "formats phones" do
    cr.e164("595 981-000000").should eq "+595981000000"
    cr.e164("595981000000@s.whatsapp.net").should eq "+595981000000"
    expect_raises(ArgumentError) { cr.e164("123") }
    cr.mask_phone("595981000000").should eq "+••••••••0000"
    cr.mask_phone("595981000000", 2).should eq "+••••••••••00"
    cr.mask_phone("595981000000", 0).should eq "+••••••••••••"
    cr.mask_phone("5959", 10).should eq "+5959"
    expect_raises(ArgumentError) { cr.mask_phone("abc") }
  end

  it "classifies jids" do
    cr.jid_kind("595981000000@s.whatsapp.net").should eq :user
    cr.jid_kind("595981000000:12@s.whatsapp.net").should eq :user
    cr.jid_kind("120363000000000000@g.us").should eq :group
    cr.jid_kind("12345@lid").should eq :lid
    cr.jid_kind("status@broadcast").should eq :status
    cr.jid_kind("1234@broadcast").should eq :broadcast
    cr.jid_kind("120363@newsletter").should eq :newsletter
    cr.jid_kind("hello").should eq :unknown
    cr.newsletter?("1@newsletter").should be_true
    cr.newsletter?("1@g.us").should be_false
    cr.status?("status@broadcast").should be_true
    cr.status?("x@broadcast").should be_false
  end

  it "validates jids" do
    cr.valid_jid?("595981000000@s.whatsapp.net").should be_true
    cr.valid_jid?("595981000000:3@s.whatsapp.net").should be_true
    cr.valid_jid?("1203630-1234567@g.us").should be_true
    cr.valid_jid?("status@broadcast").should be_true
    cr.valid_jid?("595981000000").should be_false
    cr.valid_jid?("@s.whatsapp.net").should be_false
    cr.valid_jid?("a b@s.whatsapp.net").should be_false
    cr.valid_jid?("x@example.com").should be_false
  end

  it "parses sizes" do
    cr.parse_size("10").should eq 10
    cr.parse_size("10 KB").should eq 10_240
    cr.parse_size("1.5mb").should eq 1_572_864
    cr.parse_size("2GB").should eq 2_147_483_648
    cr.parse_size("abc").should be_nil
    cr.parse_size("10 PB").should be_nil
    cr.parse_size("").should be_nil
  end

  it "parses booleans" do
    ["yes", "TRUE", "on", "1", "sí", "Y"].each { |v| cr.parse_bool(v).should be_true }
    ["no", "false", "OFF", "0", "n"].each { |v| cr.parse_bool(v).should be_false }
    cr.parse_bool("maybe").should be_nil
    cr.parse_bool("").should be_nil
  end

  it "measures edit distance" do
    cr.levenshtein("kitten", "sitting").should eq 3
    cr.levenshtein("", "abc").should eq 3
    cr.levenshtein("abc", "").should eq 3
    cr.levenshtein("same", "same").should eq 0
    cr.levenshtein("flaw", "lawn").should eq 2
  end

  it "suggests the closest option" do
    options = ["menu", "ping", "sticker", "help"]
    cr.closest("mnu", options).should eq "menu"
    cr.closest("PIGN", options).should eq "ping"
    cr.closest("zzzzzz", options).should be_nil
    cr.closest("x", [] of String).should be_nil
    cr.closest("stiker", options, 1).should eq "sticker"
  end

  it "wraps text" do
    cr.wrap("one two three four", 9).should eq "one two\nthree\nfour"
    cr.wrap("a\n\nb", 5).should eq "a\n\nb"
    cr.wrap("abcdefghij", 4).should eq "abcd\nefgh\nij"
    cr.wrap("", 5).should eq ""
    expect_raises(ArgumentError) { cr.wrap("x", 0) }
  end

  it "builds a table" do
    out = cr.table(["name", "pts"], [["ana", "10"], ["bob", "7"]])
    out.should eq "```name | pts\n-----+----\nana  | 10\nbob  | 7```"
    expect_raises(ArgumentError) { cr.table(["a", "b"], [["1"]]) }
    expect_raises(ArgumentError) { cr.table([] of String, [] of Array(String)) }
  end

  it "rolls dice" do
    random = Random.new(42)
    result = cr.roll("2d6+3", random).not_nil!
    result.rolls.size.should eq 2
    result.rolls.all? { |r| (1..6).includes?(r) }.should be_true
    result.modifier.should eq 3
    result.total.should eq result.rolls.sum + 3
    cr.roll("d20").not_nil!.rolls.size.should eq 1
    cr.roll("1d8 - 2").not_nil!.modifier.should eq -2
    cr.roll("0d6").should be_nil
    cr.roll("101d6").should be_nil
    cr.roll("2d1").should be_nil
    cr.roll("hello").should be_nil
    cr.roll("2d6+3", Random.new(1)).to_s.should contain("+ 3)")
  end

  it "chooses an option" do
    cr.choose([] of String).should be_nil
    cr.choose(["only"]).should eq "only"
    ["a", "b"].includes?(cr.choose(["a", "b"]).not_nil!).should be_true
  end

  it "accepts only safe urls" do
    cr.safe_url?("https://example.com/a.jpg").should be_true
    cr.safe_url?("http://example.com").should be_true
    cr.safe_url?("ftp://example.com/a").should be_false
    cr.safe_url?("file:///etc/passwd").should be_false
    cr.safe_url?("http://localhost:8080").should be_false
    cr.safe_url?("http://127.0.0.1/x").should be_false
    cr.safe_url?("http://10.0.0.5/x").should be_false
    cr.safe_url?("http://192.168.1.1/x").should be_false
    cr.safe_url?("http://172.16.0.1/x").should be_false
    cr.safe_url?("http://172.32.0.1/x").should be_true
    cr.safe_url?("http://169.254.169.254/latest").should be_false
    cr.safe_url?("http://[::1]/x").should be_false
    cr.safe_url?("http://printer.local/x").should be_false
    cr.safe_url?("not a url").should be_false
    cr.safe_url?("").should be_false
  end
end
