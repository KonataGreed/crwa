require "spec"
require "http/server"
require "../src/crwa"

class Crwa::Client
  def spec_remember(message : Crwa::Message)
    remember_message(message)
  end

  def spec_presence(node : Crwa::WANode)
    emit_presence(node)
  end
end

private def client : Crwa::Client
  Crwa::Client.new(File.join(Dir.tempdir, "crwa_v2_spec.json"))
end

private def message(id : String = "M1", chat : String = "595@s.whatsapp.net", text : String = "hi") : Crwa::Message
  Crwa::Message.new(id, chat, "595@s.whatsapp.net", false, false, text, nil, Time.utc)
end

describe Crwa::Rich do
  it "builds an expiring text" do
    msg = Crwa::Pb.parse(Crwa::Rich.expiring_text("bye", 86_400))
    msg.map(&.number).should eq [6]
    ext = msg[0].message
    ext.find { |f| f.number == 1 }.not_nil!.string.should eq "bye"
    ctx = ext.find { |f| f.number == 17 }.not_nil!.message
    ctx.find { |f| f.number == 25 }.not_nil!.int.should eq 86_400
    expect_raises(ArgumentError) { Crwa::Rich.expiring_text("", 10) }
    expect_raises(ArgumentError) { Crwa::Rich.expiring_text("x", 0) }
  end

  it "builds a forwarded text" do
    ext = Crwa::Pb.parse(Crwa::Rich.forwarded_text("news", 5))[0].message
    ctx = ext.find { |f| f.number == 17 }.not_nil!.message
    ctx.find { |f| f.number == 21 }.not_nil!.int.should eq 5
    ctx.find { |f| f.number == 22 }.not_nil!.bool.should be_true
    expect_raises(ArgumentError) { Crwa::Rich.forwarded_text("x", 0) }
    expect_raises(ArgumentError) { Crwa::Rich.forwarded_text("x", 128) }
    expect_raises(ArgumentError) { Crwa::Rich.forwarded_text("", 1) }
  end
end

describe Crwa::CallEvent do
  it "reads an incoming offer" do
    node = Crwa::WANode.new("call", {"from" => "111@s.whatsapp.net", "id" => "S1", "t" => "1700000000"}, [
      Crwa::WANode.new("offer", {"call-id" => "CALL1", "call-creator" => "111@s.whatsapp.net"}, [Crwa::WANode.new("video")]),
    ])
    call = Crwa::CallEvent.from_node(node).not_nil!
    call.id.should eq "CALL1"
    call.from.should eq "111@s.whatsapp.net"
    call.status.should eq "offer"
    call.offer?.should be_true
    call.video.should be_true
    call.time.should eq Time.unix(1_700_000_000)
    call.group.should be_nil
  end

  it "reads other statuses and group calls" do
    node = Crwa::WANode.new("call", {"from" => "120@g.us", "id" => "S2"}, [
      Crwa::WANode.new("terminate", {"call-id" => "C2", "call-creator" => "222@s.whatsapp.net", "group-jid" => "120@g.us"}),
    ])
    call = Crwa::CallEvent.from_node(node).not_nil!
    call.status.should eq "terminate"
    call.offer?.should be_false
    call.video.should be_false
    call.from.should eq "222@s.whatsapp.net"
    call.group.should eq "120@g.us"
  end

  it "ignores a call without data" do
    Crwa::CallEvent.from_node(Crwa::WANode.new("call", {"from" => "1@s.whatsapp.net"})).should be_nil
    Crwa::CallEvent.from_node(Crwa::WANode.new("call", {} of String => String, [Crwa::WANode.new("offer", {"call-id" => "x"})])).should be_nil
  end
end

describe Crwa::Usync do
  it "reads statuses" do
    response = Crwa::WANode.new("iq", {"type" => "result"}, [
      Crwa::WANode.new("usync", content: [Crwa::WANode.new("list", content: [
        Crwa::WANode.new("user", {"jid" => "111@s.whatsapp.net"}, [Crwa::WANode.new("status", {"t" => "1"}, "Busy")]),
        Crwa::WANode.new("user", {"jid" => "222@s.whatsapp.net"}, [Crwa::WANode.new("status", content: "Hey".to_slice)]),
        Crwa::WANode.new("user", {"jid" => "333@s.whatsapp.net"}, [Crwa::WANode.new("status")]),
        Crwa::WANode.new("user", {"jid" => "444@s.whatsapp.net"}),
      ])]),
    ])
    Crwa::Usync.abouts(response).should eq({
      "111@s.whatsapp.net" => "Busy", "222@s.whatsapp.net" => "Hey", "333@s.whatsapp.net" => "",
    })
    Crwa::Usync.abouts(Crwa::WANode.new("iq")).should be_empty
  end
end

describe "Crwa::Client message cache" do
  it "keeps messages and drops the oldest" do
    c = client
    c.cache_limit = 2
    c.spec_remember(message("A"))
    c.spec_remember(message("B"))
    c.spec_remember(message("C"))
    c.cache_size.should eq 2
    c.cached_message("595@s.whatsapp.net", "A").should be_nil
    c.cached_message("595@s.whatsapp.net", "C").not_nil!.id.should eq "C"
    c.cached_message("other@g.us", "C").should be_nil
    c.clear_cache
    c.cache_size.should eq 0
  end

  it "keeps nothing when the limit is zero" do
    c = client
    c.cache_limit = 0
    c.spec_remember(message("A"))
    c.cache_size.should eq 0
  end
end

describe "Crwa::Client presence" do
  it "remembers who is online and when they were seen" do
    c = client
    c.presence_of("595@s.whatsapp.net").should be_nil
    c.online?("595@s.whatsapp.net").should be_nil
    c.spec_presence(Crwa::WANode.new("presence", {"from" => "595:3@s.whatsapp.net", "type" => "available"}))
    c.online?("595@s.whatsapp.net").should be_true
    c.spec_presence(Crwa::WANode.new("presence", {"from" => "595@s.whatsapp.net", "type" => "unavailable", "last" => "1700000000"}))
    c.online?("595").should be_false
    c.last_seen("595@s.whatsapp.net").should eq Time.unix(1_700_000_000)
  end

  it "tracks uptime" do
    client.uptime.should be < 5.seconds
  end
end

describe "Crwa::Client argument checks" do
  it "refuses bad input before touching the socket" do
    c = client
    expect_raises(ArgumentError) { c.send_text_expiring("1", "x", 0) }
    expect_raises(ArgumentError) { c.send_forwarded_text("1", "x", 0) }
    expect_raises(ArgumentError) { c.send_table("1", ["a"], [["1", "2"]]) }
    expect_raises(ArgumentError) { c.send_image_url("1", "http://localhost/a.jpg") }
    expect_raises(ArgumentError) { c.send_document_url("1", "ftp://example.com/a.pdf") }
  end
end

describe Crwa::Fetch do
  it "downloads, follows redirects and reads the name and type" do
    server = HTTP::Server.new do |ctx|
      case ctx.request.path
      when "/go"
        ctx.response.status = HTTP::Status::FOUND
        ctx.response.headers["Location"] = "/files/pic%20one.png"
      when "/files/pic%20one.png"
        ctx.response.content_type = "image/png"
        ctx.response.print "PNGDATA"
      when "/big"
        ctx.response.print "x" * 100
      else
        ctx.response.status = HTTP::Status::NOT_FOUND
      end
    end
    address = server.bind_tcp("127.0.0.1", 0)
    spawn { server.listen }
    Fiber.yield
    base = "http://127.0.0.1:#{address.port}"

    file = Crwa::Fetch.get("#{base}/go", safe: false)
    String.new(file.data).should eq "PNGDATA"
    file.mime.should eq "image/png"
    file.name.should eq "pic one.png"

    expect_raises(Exception, /larger/) { Crwa::Fetch.get("#{base}/big", 10_i64, safe: false) }
    expect_raises(Exception, /404/) { Crwa::Fetch.get("#{base}/missing", safe: false) }
    expect_raises(ArgumentError, /unsafe/) { Crwa::Fetch.get("#{base}/go") }
    server.close
  end

  it "names files from a url" do
    Crwa::Fetch.name_of("https://a.b/x/report.pdf?v=1").should eq "report.pdf"
    Crwa::Fetch.name_of("https://a.b/").should eq "file"
    Crwa::Fetch.name_of("https://a.b").should eq "file"
  end
end
