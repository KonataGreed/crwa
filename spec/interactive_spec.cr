require "spec"
require "../src/crwa"

private def fields_of(pb : Crwa::Pb) : Hash(Int32, Bytes)
  Crwa::Arm.decode(pb.to_slice)
end

describe Crwa::Interactive do
  it "builds a buttons message" do
    buttons = [Crwa::Button.new("a", "Alpha"), Crwa::Button.new("b", "Beta")]
    outer = Crwa::Pb.parse(Crwa::Interactive.buttons("Pick one", buttons, "footer").to_slice)
    outer.map(&.number).should eq [45]

    body = outer[0].message
    body.find { |f| f.number == 2 }.not_nil!.message.find { |f| f.number == 1 }.try(&.string).should eq "Pick one"
    body.find { |f| f.number == 3 }.not_nil!.message.find { |f| f.number == 1 }.try(&.string).should eq "footer"

    native = body.find { |f| f.number == 6 }.not_nil!.message
    native.select { |f| f.number == 1 }.size.should eq 2
    first = native.find { |f| f.number == 1 }.not_nil!.message
    first.find { |f| f.number == 1 }.try(&.string).should eq "quick_reply"
    JSON.parse(first.find { |f| f.number == 2 }.not_nil!.string)["id"].as_s.should eq "a"
  end

  it "rejects bad button sets" do
    one = Crwa::Button.new("a", "A")
    expect_raises(ArgumentError) { Crwa::Interactive.buttons("hi", [] of Crwa::Button) }
    expect_raises(ArgumentError) { Crwa::Interactive.buttons("hi", [one, one]) }
    expect_raises(ArgumentError) { Crwa::Interactive.buttons("", [one]) }
    four = (1..4).map { |i| Crwa::Button.new("id#{i}", "B#{i}") }
    expect_raises(ArgumentError) { Crwa::Interactive.buttons("hi", four) }
  end

  it "builds a list message" do
    rows = [Crwa::ListRow.new("tea", "Tea", "Hot"), Crwa::ListRow.new("coffee", "Coffee")]
    pb = Crwa::Interactive.list("Menu", "Pick one", "Open", [Crwa::ListSection.new("Drinks", rows)], "footer")
    outer = Crwa::Pb.parse(pb.to_slice)
    outer.map(&.number).should eq [45]

    body = outer[0].message
    body.find { |f| f.number == 2 }.not_nil!.message.find { |f| f.number == 1 }.try(&.string).should eq "*Menu*\nPick one"
    body.find { |f| f.number == 3 }.not_nil!.message.find { |f| f.number == 1 }.try(&.string).should eq "footer"

    flow = body.find { |f| f.number == 6 }.not_nil!.message.find { |f| f.number == 1 }.not_nil!.message
    flow.find { |f| f.number == 1 }.try(&.string).should eq "single_select"
    data = JSON.parse(flow.find { |f| f.number == 2 }.not_nil!.string)
    data["title"].as_s.should eq "Open"
    data["sections"][0]["title"].as_s.should eq "Drinks"
    data["sections"][0]["rows"].as_a.size.should eq 2
  end

  it "rejects empty or oversized lists" do
    expect_raises(ArgumentError) { Crwa::Interactive.list("t", "x", "b", [] of Crwa::ListSection) }
    expect_raises(ArgumentError) do
      Crwa::Interactive.list("t", "x", "b", [Crwa::ListSection.new("empty", [] of Crwa::ListRow)])
    end
    rows = (1..11).map { |i| Crwa::ListRow.new("r#{i}", "Row #{i}") }
    expect_raises(ArgumentError) { Crwa::Interactive.list("t", "x", "b", [Crwa::ListSection.new("s", rows)]) }
  end

  it "reads a button tap" do
    tap = Crwa::Pb.new.msg(43, Crwa::Pb.new.str(1, "yes").str(2, "Yes"))
    Crwa::Interactive.reply(fields_of(tap)).should eq({"yes", "Yes"})
  end

  it "reads a list row tap" do
    row = Crwa::Pb.new.str(1, "tea")
    tap = Crwa::Pb.new.msg(39, Crwa::Pb.new.str(1, "Tea").msg(3, row))
    Crwa::Interactive.reply(fields_of(tap)).should eq({"tea", "Tea"})
  end

  it "ignores messages that are not taps" do
    Crwa::Interactive.reply(fields_of(Crwa::Pb.new.str(1, "hello"))).should be_nil
  end

  it "keeps the tapped id on the message" do
    msg = Crwa::Message.new("1", "c@s.whatsapp.net", "s@s.whatsapp.net", false, false, "Yes", nil, Time.utc, "yes")
    msg.button.should eq "yes"
    plain = Crwa::Message.new("1", "c@s.whatsapp.net", "s@s.whatsapp.net", false, false, "hi", nil, Time.utc)
    plain.button.should be_nil
  end
end

describe Crwa::ClientPayload do
  it "puts the OS version in the user agent" do
    Crwa::ClientPayload.os_version = "13"
    version = String.new(Crwa::Arm.decode(Crwa::ClientPayload.user_agent)[5])
    Crwa::ClientPayload.os_version = "0.1"
    version.should eq "13"
  end
end
