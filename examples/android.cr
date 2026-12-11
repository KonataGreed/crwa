require "../src/crwa"

# Experimental: register as an Android 13 device instead of Chrome on Linux.
# No argument -> QR code. With a phone number -> pairing code.
#   crystal run examples/android.cr
#   crystal run examples/android.cr -- Number without prefix and without spaces
session = "crwa/android_session.json"
phone = ARGV[0]?

client = Crwa::Client.new(session)
client.browser = Crwa::Browsers::ANDROID_PHONE

client.on_qr { |qr| Crwa::QR.print(qr) }
client.on_pairing_code { |code| puts "code: #{code}" }
client.on_connected { puts "linked as #{client.me}" }

if phone && !File.exists?(session)
  client.pair_phone(phone)
end

client.connect
