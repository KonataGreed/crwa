<div align="center">

<img src="logo.png" width="140" alt="crwa logo">

</div>

crwa is a WebSockets-based Crystal library for interacting with the WhatsApp Web API.

![Crystal](https://img.shields.io/badge/Crystal-%3E%3D%201.0-000000?logo=crystal&logoColor=white)
![Version](https://img.shields.io/badge/version-0.8.0-blue)
![Code size](https://img.shields.io/github/languages/code-size/KonataGreed/crwa)
![License](https://img.shields.io/badge/license-MIT-green)

> [!CAUTION]
> This project is not affiliated, associated, authorized, endorsed by, or in any way officially connected with WhatsApp or any of its subsidiaries or its affiliates. The official WhatsApp website can be found at whatsapp.com.
>
> We discourage any stalkerware, bulk or automated messaging usage.

## crwa

crwa does not require a browser to interface with WhatsApp Web, it does so directly using a WebSocket. The Noise handshake, Signal encryption, protobuf and QR generation are all written in Crystal.

- crwa supports the multi-device version of WhatsApp.
- Sessions are saved to a JSON file and restored on the next run.
- If the connection drops, crwa reconnects on its own.

## Index

- [Install](#install)
- [Example](#example)
- [Connecting](#connecting)
- [Handling events](#handling-events)
- [Sending messages](#sending-messages)
- [Groups](#groups)
- [Commands](#commands)
- [Multiple sessions](#multiple-sessions)
- [Tests](#tests)

## Install

Add it to your `shard.yml`:

```yaml
dependencies:
  crwa:
    github: KonataGreed/crwa
```

Then run:

```sh
shards install
```

Then require it:

```crystal
require "crwa"
```

OpenSSL is required. FFmpeg is optional and only used to convert stickers and voice notes.

On Termux:

```sh
pkg install crystal shards ffmpeg
```

## Example

```crystal
require "crwa"

client = Crwa::Client.new("session.json")

client.on_pairing_code { |code| puts code }

client.on_message do |msg|
  client.reply(msg, "pong") if msg.command == "ping"
end

client.pair_phone("595...")
client.connect
```

## Connecting

### Starting socket with QR-CODE

```crystal
client = Crwa::Client.new("session.json")

client.on_qr { |qr| puts qr }

client.connect
```

You can change the browser name with `client.browser = Crwa::Browsers::FIREFOX`.

### Starting socket with pairing code

Pass the phone number with the country code, digits only. Do not include `+`, `()` or `-`.

```crystal
client = Crwa::Client.new("session.json")

client.on_pairing_code { |code| puts code }

client.pair_phone("595...")
client.connect
```

### Saving & restoring sessions

You don't want to scan the QR every time you connect. `Crwa::Client.new` takes the path of a session file. If it holds valid credentials, crwa connects without asking for a QR or a code.

## Handling events

```crystal
client.on_connected { puts "connected" }
client.on_disconnect { |reason| puts reason }
client.on_logged_out { puts "logged out" }
client.on_error { |ex| puts ex.message }

client.on_message { |msg| puts msg.text }
client.on_receipt { |r| puts r.type }
client.on_presence { |p| puts "#{p.jid} #{p.online}" }
client.on_chat_state { |s| puts s.state }
client.on_group_event { |e| puts "#{e.group} #{e.action}" }
client.on_history { |h| puts h }
```

`on_node` gives you every raw node, if you need to go lower.

## Sending messages

Chats are addressed by JID, for example `595...@s.whatsapp.net` for a person or `...@g.us` for a group.

### Text

```crystal
client.send_text(jid, "Hello")
client.reply(msg, "Hello")
client.reply_quoted(msg, "Hello")
client.send_mentions(jid, "Hi @595...", ["595...@s.whatsapp.net"])
```

### Media

```crystal
client.send_image(jid, "photo.jpg", "caption")
client.send_video(jid, "clip.mp4", "caption")
client.send_audio(jid, "song.mp3")
client.send_audio(jid, "note.ogg", voice: true)
client.send_document(jid, "file.pdf", "caption")
client.send_gif(jid, "loop.mp4")
```

### Stickers

```crystal
client.send_sticker(jid, "sticker.webp")
client.send_sticker_from(jid, "image.png")
```

Sound stickers carry audio with the sticker:

```crystal
client.send_sound_sticker(jid, "cat.png", "meow.mp3", max_seconds: 5)
```

### Other messages

```crystal
client.send_location(jid, -25.28, -57.63, "Asuncion")
client.send_contact(jid, "John", "595...")
client.send_poll(jid, "Pizza tonight?", ["Yes", "No"])
client.react(msg, "🔥")
client.edit_message(jid, id, "new text")
client.delete_message(jid, id)
```

### Raw protobuf

```crystal
client.send_pb(jid) do |pb|
  # build the message yourself
end
```

### Presence & read receipts

```crystal
client.mark_read(msg)
client.send_presence(true)
client.send_chat_state(jid, "composing")
client.subscribe_presence(jid)
```

## Groups

```crystal
group = client.create_group("My group", ["595...@s.whatsapp.net"])

client.group_info(jid)
client.groups
client.add_members(jid, people)
client.kick(jid, people)
client.promote(jid, people)
client.demote(jid, people)
client.set_subject(jid, "New name")
client.set_description(jid, "New description")
client.set_announce(jid, true)
client.set_locked(jid, true)
client.invite_link(jid)
client.join_group(link)
client.leave_group(jid)
```

Channels:

```crystal
client.create_channel("Name", "Description")
client.follow_channel(jid)
client.unfollow_channel(jid)
client.channel_info(key)
```

## Commands

```crystal
router = Crwa::Router.new("!")

router.command("ping", "p") { |msg, args| client.reply(msg, "pong") }
router.fallback { |msg, name, args| client.reply(msg, "unknown: #{name}") }

client.on_message { |msg| router.handle(msg) }
```

Wait for an answer from the user:

```crystal
answer = client.ask(msg.chat, "What's your name?", msg.sender, 30.seconds)
```

Throttle users:

```crystal
cooldown = Crwa::Cooldown.new(3.seconds)

client.on_message do |msg|
  next unless cooldown.ready?(msg.sender)
  # ...
end
```

## Multiple sessions

```crystal
bots = Crwa::Manager.new("sessions")

bots.add("main", "595...")
bots.start("main")
bots.run
```

## Tests

```sh
crystal spec spec
```

Specs that touch media need FFmpeg.

## License

Copyright (c) 2026 KonataGreed
