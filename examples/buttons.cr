require "../src/crwa"

client = Crwa::Client.new("crwa/session.json")

client.on_qr { |qr| Crwa::QR.print(qr) }

client.on_message do |msg|
  next if msg.from_me?

  # a tap on a button or a list row arrives as a normal message
  if choice = msg.button
    client.reply(msg, "You picked #{choice} (#{msg.text})")
    next
  end

  case msg.command
  when "menu"
    client.send_buttons(msg.chat, "What do you want to do?", {"ping" => "Ping", "about" => "About"}, "crwa")
  when "list"
    drinks = Crwa::ListSection.new("Drinks", [
      Crwa::ListRow.new("tea", "Tea", "Hot, no sugar"),
      Crwa::ListRow.new("coffee", "Coffee"),
    ])
    client.send_list(msg.chat, "Menu", "Pick something", "Open", [drinks])
  end
end

client.connect
