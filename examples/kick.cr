require "../src/crwa"

# Usage: crystal run examples/kick.cr -- <group jid> <member jid>
group = ARGV[0]? || abort("usage: crystal run examples/kick.cr -- <group jid> <member jid>")
member = ARGV[1]? || abort("usage: crystal run examples/kick.cr -- <group jid> <member jid>")

client = Crwa::Client.new("crwa/session.json")
client.on_connected do
  client.kick(group, [member])
  puts "removed #{member} from #{group}"
  exit 0
end
client.connect
