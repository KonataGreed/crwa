require "../src/crwa"

client = Crwa::Client.new("crwa/session.json")

unless File.exists?("crwa/session.json")
  print "Número (sin +): "; STDOUT.flush
  phone = (STDIN.gets(chomp: true) || "").gsub(/\D/, "")
  abort("Número inválido") if phone.empty?
  client.on_pairing_code { |code| puts "Código: #{code}"; STDOUT.flush }
  client.pair_phone(phone)
end

client.on_connected { puts "OK: #{client.me}"; STDOUT.flush }

client.on_message do |msg|
  t0 = Time.utc
  cmd = msg.text.strip
  next if cmd.empty?
  # Evita responder a las propias respuestas del bot
  next if msg.from_me? && (cmd.starts_with?("ms:") || cmd.starts_with?("conn="))
  next if msg.from_me? && !cmd.starts_with?("!")

  puts "[MSG] from_me=#{msg.from_me?} chat=#{msg.chat} cmd=#{cmd.inspect}"; STDOUT.flush

  case cmd
  when "!ping+"
    client.send_text(msg.chat, "ms: #{(Time.utc - t0).total_milliseconds.round(2)}")
  when "!check"
    files = %w[session.json session.json.signal session.json.senderkeys].all? { |f| File.exists?(f) }
    client.send_text(msg.chat, "conn=#{client.connected?} files=#{files} me=#{client.me}")
  when "!hola"
    client.send_text(msg.chat, "Hola, funcionando desde crwa.")
  when /^!echo\s+(.+)$/
    client.send_text(msg.chat, $1)
  end
end

client.connect
