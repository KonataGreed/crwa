require "spec"
require "../src/crwa"

describe "Crwa::Client#send" do
  it "refuses an empty send before it touches the socket" do
    client = Crwa::Client.new(File.join(Dir.tempdir, "crwa_send_spec.json"))
    expect_raises(ArgumentError) { client.send("595981000000") }
  end

  it "refuses two content keys before it touches the socket" do
    client = Crwa::Client.new(File.join(Dir.tempdir, "crwa_send_spec.json"))
    expect_raises(ArgumentError) { client.send("595981000000", image: "a.jpg", video: "b.mp4") }
  end
end
