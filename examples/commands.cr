require "../src/crwa"

client = Crwa::Client.new("crwa/session.json")
router = Crwa::Router.new("!")
cooldown = cr.cooldown(3.seconds)

router.before { |msg, _name| !msg.from_me? && cooldown.ready?(msg.sender) }

router.command("ping", "p") { |msg, _args| client.reply(msg, "pong") }

router.command("say") do |msg, args|
  client.reply(msg, args.empty? ? "say what?" : args.join(" "))
end

router.command("name") do |msg, _args|
  if answer = client.ask(msg.chat, "What's your name?", msg.sender, 30.seconds)
    client.reply(msg, "Nice to meet you, #{answer.text}")
  else
    client.reply(msg, "No answer, never mind.")
  end
end

router.command("help") { |msg, _args| client.reply(msg, router.help("Commands")) }
router.fallback { |msg, name, _args| client.reply(msg, "Unknown command: #{name}") }

client.on_qr { |qr| Crwa::QR.print(qr) }
client.on_message { |msg| router.handle(msg) }
client.connect
