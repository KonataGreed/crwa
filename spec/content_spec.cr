require "spec"
require "../src/crwa"

private def parse(pb : Crwa::Pb) : {Bytes, Hash(Int32, Bytes)}
  plain = pb.to_slice
  {plain, Crwa::Arm.decode(plain)}
end

describe Crwa::Content do
  it "reads a location" do
    place = Crwa::Pb.new.double(1, -25.28).double(2, -57.63).str(3, "Asuncion").str(4, "Paraguay")
    plain, msg = parse(Crwa::Pb.new.msg(5, place))
    extras = Crwa::Content.read(plain, msg)
    extras.kind.should eq :location
    loc = extras.location.not_nil!
    loc.latitude.should eq(-25.28)
    loc.longitude.should eq(-57.63)
    loc.name.should eq "Asuncion"
    loc.address.should eq "Paraguay"
    extras.any?.should be_true
  end

  it "reads one contact and a contacts array" do
    vcard = "BEGIN:VCARD\nVERSION:3.0\nFN:Ana\nTEL;type=CELL;waid=595981000001:+595981000001\nEND:VCARD"
    one = Crwa::Pb.new.str(1, "Ana").str(16, vcard)
    _, msg = parse(Crwa::Pb.new.msg(4, one))
    contacts = Crwa::Content.read_contacts(msg)
    contacts.size.should eq 1
    contacts[0].name.should eq "Ana"
    contacts[0].phone.should eq "595981000001"

    many = Crwa::Pb.new.str(1, "Two").msg(2, one).msg(2, Crwa::Pb.new.str(1, "Bob").str(16, "BEGIN:VCARD\nTEL:+595 981 000002\nEND:VCARD"))
    plain, msg2 = parse(Crwa::Pb.new.msg(13, many))
    list = Crwa::Content.read(plain, msg2).contacts
    list.map(&.name).should eq ["Ana", "Bob"]
    list[1].phone.should eq "595981000002"
    Crwa::Content.kind(msg2).should eq :contact
  end

  it "reads a poll" do
    poll = Crwa::Pb.new.str(2, "Pizza?").msg(3, Crwa::Pb.new.str(1, "Yes")).msg(3, Crwa::Pb.new.str(1, "No")).int(4, 1)
    plain, msg = parse(Crwa::Pb.new.msg(64, poll))
    extras = Crwa::Content.read(plain, msg)
    extras.kind.should eq :poll
    extras.poll.not_nil!.name.should eq "Pizza?"
    extras.poll.not_nil!.options.should eq ["Yes", "No"]
    extras.poll.not_nil!.selectable.should eq 1
  end

  it "tells the kind of a message" do
    Crwa::Content.kind(Crwa::Arm.decode(Crwa::Pb.new.str(1, "hi").to_slice)).should eq :text
    Crwa::Content.kind(Crwa::Arm.decode(Crwa::Pb.new.msg(3, Crwa::Pb.new.str(2, "image/jpeg")).to_slice)).should eq :image
    Crwa::Content.kind(Crwa::Arm.decode(Crwa::Pb.new.msg(26, Crwa::Pb.new.str(5, "image/webp")).to_slice)).should eq :sticker
  end

  it "detects view once" do
    inner = Crwa::Pb.new.msg(3, Crwa::Pb.new.str(2, "image/jpeg"))
    wrapped = Crwa::Pb.new.msg(37, Crwa::Pb.new.msg(1, inner))
    Crwa::Content.view_once?(wrapped.to_slice).should be_true
    Crwa::Content.view_once?(inner.to_slice).should be_false
    Crwa::Content.view_once?(Bytes.empty).should be_false
  end

  it "keeps new Message fields optional" do
    msg = Crwa::Message.new("1", "c@s.whatsapp.net", "s@s.whatsapp.net", false, false, "hi", nil, Time.utc)
    msg.kind.should eq :text
    msg.location.should be_nil
    msg.contacts.should be_empty
    msg.poll.should be_nil
    msg.view_once?.should be_false
  end
end
