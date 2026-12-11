require "../src/crwa"

client = Crwa::Client.new("crwa/session.json")

client.on_qr { |qr| Crwa::QR.print(qr) }
client.on_connected { puts "online as #{client.me}" }
client.on_message { |msg| puts "#{msg.sender}: #{msg.text}" }

client.connect
