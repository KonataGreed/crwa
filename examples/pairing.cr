require "../src/crwa"

# crystal run examples/pairing.cr -- 595XXXXXXXXX
phone = ARGV[0]? || abort("usage: crystal run examples/pairing.cr -- <phone with country code>")

client = Crwa::Client.new("crwa/session.json")

client.on_pairing_code { |code| puts "WhatsApp > Linked devices > Link with phone number, then type: #{code}" }
client.on_connected { puts "linked as #{client.me}" }

client.pair_phone(phone) unless File.exists?("crwa/session.json")
client.connect
