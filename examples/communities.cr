require "../src/crwa"

# One-shot: prints each community and how many groups it has, then exits.
client = Crwa::Client.new("crwa/session.json")
client.on_connected do
  client.communities.each do |c|
    puts "#{c.name} (#{c.jid}): #{c.groups.size} groups"
  end
  exit 0
end
client.connect
