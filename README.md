<div align="center">

# crwa

**A WhatsApp Web multi-device library for Crystal.**

![Crystal](https://img.shields.io/badge/Crystal-000000?logo=crystal&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-blue)

</div>

crwa talks to WhatsApp Web directly over WebSocket, with no browser. QR generation and encryption are written in Crystal, so there are no C helpers and no `libqrencode`.

## Install

```sh
pkg install crystal shards
shards install
```

Requires OpenSSL. FFmpeg is optional (media conversion).

## Usage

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

## Features

- QR and pairing-code login
- Messages, media and stickers
- Groups and channels
- Reactions, polls and presence
- Custom protobuf messages
- Command router and rate limits
- Multiple sessions
- Automatic reconnection

## Tests

```sh
crystal spec spec
```

Some media tests require FFmpeg.

## Disclaimer

This project is not affiliated, associated, authorized, endorsed by, or in any way officially connected with WhatsApp or Meta. "WhatsApp" and related names and marks are trademarks of their respective owners.

Please don't use it for spam, stalkerware, or bulk messaging.

## License

MIT
