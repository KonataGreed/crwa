# crwa

WhatsApp Web multi-device library for Crystal.

QR generation and encryption run in Crystal, without C helpers or `libqrencode`.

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

## Install

```sh
pkg install crystal shards
shards install
```

Requires OpenSSL. FFmpeg is optional for media conversion.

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

Unofficial project. Not affiliated with WhatsApp or Meta.
