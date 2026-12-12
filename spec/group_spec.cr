require "spec"
require "../src/crwa"

private def person(jid : String, admin : String? = nil) : Crwa::WANode
  attrs = {"jid" => jid}
  attrs["type"] = admin if admin
  Crwa::WANode.new("participant", attrs)
end

describe Crwa::Group do
  it "reads a full group node" do
    node = Crwa::WANode.new("group", {"id" => "120363000", "subject" => "Team", "creator" => "111@s.whatsapp.net", "creation" => "1700000000"}, [
      person("111@s.whatsapp.net", "superadmin"),
      person("222@s.whatsapp.net", "admin"),
      person("333@s.whatsapp.net"),
      Crwa::WANode.new("description", {"id" => "D1"}, [Crwa::WANode.new("body", content: "About us")]),
      Crwa::WANode.new("announcement"),
      Crwa::WANode.new("ephemeral", {"expiration" => "86400"}),
      Crwa::WANode.new("membership_approval_mode", content: [Crwa::WANode.new("group_join", {"state" => "on"})]),
    ])
    group = Crwa::Group.from_node(node)
    group.jid.should eq "120363000@g.us"
    group.subject.should eq "Team"
    group.owner.should eq "111@s.whatsapp.net"
    group.created.should eq Time.unix(1_700_000_000)
    group.description.should eq "About us"
    group.announce.should be_true
    group.locked.should be_false
    group.ephemeral.should eq 86_400
    group.join_approval.should be_true
    group.size.should eq 3
    group.admins.map(&.jid).should eq ["111@s.whatsapp.net", "222@s.whatsapp.net"]
  end

  it "has safe defaults for a bare node" do
    group = Crwa::Group.from_node(Crwa::WANode.new("group", {"id" => "1@g.us"}))
    group.jid.should eq "1@g.us"
    group.subject.should eq ""
    group.owner.should eq ""
    group.created.should be_nil
    group.description.should eq ""
    group.announce.should be_false
    group.ephemeral.should eq 0
    group.join_approval.should be_false
    group.size.should eq 0
    group.owner?("111@s.whatsapp.net").should be_false
  end

  it "reads a description sent as bytes and an approval that is off" do
    node = Crwa::WANode.new("group", {"id" => "9"}, [
      Crwa::WANode.new("description", content: [Crwa::WANode.new("body", content: "hi".to_slice)]),
      Crwa::WANode.new("locked"),
      Crwa::WANode.new("membership_approval_mode", content: [Crwa::WANode.new("group_join", {"state" => "off"})]),
    ])
    group = Crwa::Group.from_node(node)
    group.description.should eq "hi"
    group.locked.should be_true
    group.join_approval.should be_false
  end

  it "checks members, admins and the owner" do
    node = Crwa::WANode.new("group", {"id" => "5", "creator" => "111:7@s.whatsapp.net"}, [
      person("111@s.whatsapp.net", "superadmin"), person("222@s.whatsapp.net"),
    ])
    group = Crwa::Group.from_node(node)
    group.member?("222:3@s.whatsapp.net").should be_true
    group.member?("999@s.whatsapp.net").should be_false
    group.admin?("111@s.whatsapp.net").should be_true
    group.admin?("222@s.whatsapp.net").should be_false
    group.owner?("111@s.whatsapp.net").should be_true
    group.owner?("222@s.whatsapp.net").should be_false
  end

  it "still builds with only the old three fields" do
    group = Crwa::Group.new("1@g.us", "Old", [Crwa::Participant.new("1@s.whatsapp.net", false)])
    group.owner.should eq ""
    group.size.should eq 1
  end
end

describe "LID groups" do
  it "reads the phone number of each participant" do
    node = Crwa::WANode.new("group", {"id" => "1@g.us"}, [
      Crwa::WANode.new("participant", {"jid" => "9146@lid", "phone_number" => "595123@s.whatsapp.net", "type" => "admin"}),
      Crwa::WANode.new("participant", {"jid" => "222@s.whatsapp.net"}),
    ])
    group = Crwa::Group.from_node(node)
    group.participants.first.phone.should eq "595123@s.whatsapp.net"
    group.participants.last.phone.should eq ""
  end
end
