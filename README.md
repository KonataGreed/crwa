<div align="center">

<img src="logo.png" width="110" alt="crwa">

# crwa

WhatsApp Web multi-device library for Crystal.

![Crystal](https://img.shields.io/badge/Crystal-%3E%3D%201.0-000000?style=for-the-badge&logo=crystal&logoColor=white)
![Version](https://img.shields.io/badge/version-0.8.0-blue?style=for-the-badge)
![License](https://img.shields.io/badge/license-MIT-green?style=for-the-badge)
![Unofficial](https://img.shields.io/badge/unofficial-lightgrey?style=for-the-badge)

[Install](#install) · [Quick start](#quick-start) · [Examples](#examples) · [Features](#features) · [Tests](#tests)

</div>

---

crwa connects to WhatsApp Web over a plain WebSocket. No browser, no Node. The Noise handshake, Signal encryption, protobuf and QR code are all implemented in Crystal.

## Install

Add it to your `shard.yml`:

```yaml
dependencies:
  crwa:
    github: KonataGreed/crwa
```

```sh
shards install
```

Needs OpenSSL. FFmpeg is only used for converting stickers and voice notes.

On Termux:

```sh
pkg install crystal shards ffmpeg
```

## Quick start

```crystal
require "crwa"

client = Crwa::Client.new("session.json")

client.on_pairing_code { |code| puts "Code: #{code}" }

client.on_message do |msg|
  client.reply(msg, "pong") if msg.command == "ping"
end

client.pair_phone("595...")
client.connect
```

Use `on_qr` instead of `pair_phone` if you prefer scanning a QR. The session is saved to `session.json`, so you only pair once. If the connection drops, `connect` retries with a backoff of up to 30 seconds.

## Examples

**Commands**

```crystal
router = Crwa::Router.new("!")

router.command("ping", "p") { |msg, args| client.reply(msg, "pong") }
router.fallback { |msg, name, args| client.reply(msg, "unknown: #{name}") }

client.on_message { |msg| router.handle(msg) }
```

**Media, polls and reactions**

```crystal
client.send_image(chat, "photo.jpg", "hello")
client.send_poll(chat, "Pizza tonight?", ["Yes", "No"])
client.react(msg, "🔥")
```

**Sound stickers**

```crystal
client.send_sound_sticker(chat, "cat.png", "meow.mp3", max_seconds: 5)
```

**Several sessions**

```crystal
bots = Crwa::Manager.new("sessions")

bots.add("main", "595...")
bots.start("main")
bots.run
```

**Rate limits**

```crystal
cooldown = Crwa::Cooldown.new(3.seconds)

client.on_message do |msg|
  next unless cooldown.ready?(msg.sender)
  # ...
end
```

## Features

| | |
|---|---|
| Login | QR or pairing code, saved session, auto reconnect |
| Messages | Text, reply, edit, delete, mentions, location, contacts, polls |
| Media | Images, video, audio, voice notes, documents, GIFs, stickers, sound stickers |
| Groups | Create, info, members, admin actions, invite links, locks |
| Channels | Create, follow, unfollow, info |
| Presence | Online, typing, read receipts, presence updates |
| Tools | Command router, cooldowns, `ask` / `wait_for` replies, multiple sessions |
| Low level | Send raw protobuf with `send_pb`, listen to raw nodes with `on_node` |

## Tests

```sh
crystal spec spec
```

Specs that touch media need FFmpeg installed.

## Disclaimer

crwa is not affiliated with, authorized by, or endorsed by WhatsApp or Meta. "WhatsApp" and related names and marks belong to their owners. Don't use it for spam, stalkerware or bulk messaging.

## License

MIT
