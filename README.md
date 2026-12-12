<div align="center">

<img src="logo.png" width="140" alt="crwa logo">

</div>

crwa is a WhatsApp Web (multi-device) library for Crystal. It talks to WhatsApp over a plain WebSocket, so there is no browser, no Node and no headless Chrome in the picture.

![Crystal](https://img.shields.io/badge/Crystal-%3E%3D%201.0-000000?logo=crystal&logoColor=white)
![Version](https://img.shields.io/badge/version-2.0.0-blue)
![Code size](https://img.shields.io/github/languages/code-size/KonataGreed/crwa)
![License](https://img.shields.io/badge/license-MIT-green)

> [!CAUTION]
> This project is not affiliated, associated, authorized, endorsed by, or in any way officially connected with WhatsApp or any of its subsidiaries or its affiliates. The official WhatsApp website can be found at whatsapp.com.
>
> We discourage any stalkerware, bulk or automated messaging usage.

## What's inside

Most of the protocol lives in this repo, written in Crystal:

- the Noise handshake and the certificate checks that go with it
- Signal sessions and group sender keys
- the binary node codec and a small protobuf encoder/decoder
- Ed25519, XEdDSA and AES-GCM
- the QR renderer (`Crwa::QR`)

OpenSSL is still required. The code above builds on its SHA/MD5 digests and AES ciphers, and Crystal uses it for the TLS of the WebSocket and the media downloads. FFmpeg is optional and only used to convert stickers and voice notes.

Sessions are saved to disk and restored on the next run, and if the connection drops crwa reconnects on its own.

## Index

- [Install](#install)
- [Quick start](#quick-start)
- [Connecting](#connecting)
- [LID addresses](#lid-addresses)
- [Handling events](#handling-events)
- [Sending messages](#sending-messages)
- [Buttons and lists](#buttons-and-lists-experimental)
- [Cards](#cards)
- [Groups](#groups)
- [Communities](#communities)
- [Commands](#commands)
- [Multiple sessions](#multiple-sessions)
- [Examples](#examples)
- [Project layout](#project-layout)
- [Debugging](#debugging)
- [Tests](#tests)

## Install

Add it to your `shard.yml`:

```yaml
dependencies:
  crwa:
    github: KonataGreed/crwa
```

Then run `shards install` and require it:

```crystal
require "crwa"
```

On Termux:

```sh
pkg install crystal shards ffmpeg
```

## Quick start

```crystal
require "crwa"

client = Crwa::Client.new("session.json")

client.on_qr { |qr| Crwa::QR.print(qr) }

client.on_message do |msg|
  client.reply(msg, "pong") if msg.command == "ping"
end

client.connect
```

Scan the QR with WhatsApp > Linked devices. The next run reuses `session.json` and connects straight away.

## Connecting

### QR code

`on_qr` gives you the raw QR text, not a picture. `Crwa::QR.print` draws it in the terminal:

```crystal
client = Crwa::Client.new("session.json")

client.on_qr { |qr| Crwa::QR.print(qr) }

client.connect
```

If you would rather render it yourself, `Crwa::QR.render(qr)` returns the string without printing it.

### Pairing code

Pass the phone number with the country code, digits only. No `+`, spaces, `()` or `-`.

```crystal
client = Crwa::Client.new("session.json")

client.on_pairing_code { |code| puts code }

client.pair_phone("595...")
client.connect
```

Then open WhatsApp > Linked devices > Link with phone number and type the code.

### Browser profile

WhatsApp shows the linked device as a browser. Pick one before connecting:

```crystal
client.browser = Crwa::Browsers::FIREFOX
```

Available: `CHROME` (default), `FIREFOX`, `ANDROID_CHROME` and `ANDROID_PHONE`.

The two Android profiles are experimental. They register the device as Android 13 and send that version in the user agent. They work with both the QR and the pairing code (see `examples/android.cr`), but WhatsApp may treat them differently from the desktop profiles, so test with a number you can afford to lose.

### Sessions

`Crwa::Client.new` takes the path of a session file. If it holds valid credentials, crwa connects without asking for a QR or a code.

Next to it crwa keeps a few companion files: `.prekeys`, `.signal`, `.senderkeys`, `.account` and `.lids`. Back them up together and keep all of them out of git.

The Noise certificate is checked on every connection and the intermediate key is pinned on first use. A bad leaf signature only logs a warning by default; set `Crwa::Cert.strict = true` to make it fatal.

## LID addresses

WhatsApp is moving contacts to privacy IDs that end in `@lid`. A private chat can show up as `1234@lid` instead of a phone JID, and `msg.chat` and `msg.sender` hold whatever WhatsApp sent. Replying to `msg.chat` works either way.

crwa learns the phone/LID pairs from incoming messages and keeps them in `<session>.lids`:

```crystal
client.phone_for("1234@lid")      # phone JID, or nil if we haven't seen the pair yet
client.lid_for("595...")          # LID; asks the server when it isn't cached
client.lids                       # every pair learned so far
client.fetch_lids(["595..."])     # force a server lookup
```

When you send to a phone number whose LID is already known, the message goes to the LID. Sending never waits on a lookup.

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

`on_node` gives you every raw node if you need to go lower.

## Sending messages

Chats are addressed by JID, for example `595...@s.whatsapp.net` for a person or `...@g.us` for a group.

### One call: cr.send

`cr.send` takes a chat and one content key, and returns the id of the message it sent.

```crystal
cr.send(jid, "Hello")
cr.send(jid, "Hi @595...", mentions: ["595...@s.whatsapp.net"])
cr.send(jid, "Hello", quoted: msg)
cr.send(jid, image: "photo.jpg", caption: "Sunset")
cr.send(jid, video: "clip.mp4", gif: true)
cr.send(jid, audio: "note.ogg", voice: true)
cr.send(jid, document: "file.pdf", caption: "Invoice")
cr.send(jid, sticker: "sticker.webp")
cr.send(jid, location: {-25.28, -57.63}, name: "Asuncion")
cr.send(jid, contact: "595...", name: "John")
cr.send(jid, poll: "Pizza tonight?", choices: ["Yes", "No"], selectable: 1)
cr.send(jid, "What now?", buttons: {"ping" => "Ping"}, footer: "footer")
cr.send(jid, "Pick one", title: "Menu", button: "Open", list: [section])
cr.send(jid, react: "🔥", on: msg)
cr.send(jid, "Fixed text", edit: msg)
cr.send(jid, delete: msg)
cr.send(jid, forward: msg)
cr.send(jid, pin: msg, duration: 86_400)
cr.send(jid, unpin: msg)
```

Each call sends one thing. `forward` sends the text as forwarded, or downloads the media and uploads it again. Text can go alone, or with `image`, `video` or `document` as the caption, with `buttons` and `list` as the body, and with `edit` as the new text. `quoted:` and `mentions:` only go with plain text. The `send_*` methods keep working.

### Text

```crystal
client.send_text(jid, "Hello")
client.reply(msg, "Hello")
client.reply_quoted(msg, "Hello")
client.send_mentions(jid, "Hi @595...", ["595...@s.whatsapp.net"])
```

### More message types

```crystal
client.send_view_once(jid, "photo.jpg", "caption")
client.send_link_preview(jid, "look https://crystal-lang.org", "https://crystal-lang.org", "Crystal", "A programming language", "thumb.jpg")
client.send_contacts(jid, [{"Ana", "595..."}, {"Bob", "595..."}])
client.send_group_invite(jid, group_jid, "Group name", "Join us")
client.pin_message(msg, Crwa::Rich::PIN_DAY)
client.unpin_message(msg)
client.mention_all(group_jid, "Meeting at 5")
```

`pin_message` takes a duration in seconds: `Crwa::Rich::PIN_DAY`, `PIN_WEEK` or `PIN_MONTH`. `send_view_once` takes an image or a video.

### Reading more types

`msg.kind` tells what arrived: `:text`, `:image`, `:video`, `:audio`, `:document`, `:sticker`, `:location`, `:live_location`, `:contact`, `:poll` or `:interactive`. Locations, contacts and polls come with their data, and none of them need text:

```crystal
client.on_message do |msg|
  case msg.kind
  when :location
    loc = msg.location.not_nil!
    client.reply(msg, "#{loc.latitude}, #{loc.longitude} #{loc.name}")
  when :contact
    msg.contacts.each { |c| client.reply(msg, "#{c.name}: #{c.phone}") }
  when :poll
    client.reply(msg, msg.poll.not_nil!.options.join(", "))
  end
  puts "view once" if msg.view_once?
end
```

Votes on a poll are encrypted and are not read yet.

### Reactions, deletes and edits

Other people's reactions, deletes and edits come in as their own events, not through `on_message`:

```crystal
client.on_reaction { |r| puts "#{r.sender} reacted #{r.emoji} to #{r.id}" unless r.removed? }
client.on_revoke { |r| puts "#{r.sender} deleted #{r.id}" }
client.on_edit { |e| puts "#{e.id} is now: #{e.text}" }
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

### Presence and read receipts

```crystal
client.mark_read(msg)
client.send_presence(true)
client.send_chat_state(jid, "composing")
client.subscribe_presence(jid)
```

## Buttons and lists (experimental)

```crystal
client.send_buttons(jid, "What now?", {"ping" => "Ping", "about" => "About"}, "footer text")

drinks = Crwa::ListSection.new("Drinks", [
  Crwa::ListRow.new("tea", "Tea", "Hot, no sugar"),
  Crwa::ListRow.new("coffee", "Coffee"),
])
client.send_list(jid, "Menu", "Pick something", "Open", [drinks])
```

A message takes 1 to 3 buttons, a list takes up to 10 rows in total. Ids must be unique.

When someone taps an option it arrives as a normal message: `msg.button` holds the id you gave and `msg.text` holds the label.

```crystal
client.on_message do |msg|
  case msg.button
  when "ping" then client.reply(msg, "pong")
  when "tea"  then client.reply(msg, "One tea coming up")
  end
end
```

This feature is experimental because the rendering is not up to the library. WhatsApp decides what a linked device may show, and it has changed that before. If the server rejects a send you will see a warning in the log. If it accepts the message but the other phone shows nothing useful, that is WhatsApp's choice for that client. Both methods take an optional `nodes:` argument so you can attach extra stanza children while experimenting.

### Native buttons and carousel

Beyond quick replies and lists, WhatsApp has native flow buttons that open a link, copy a code, call a number or ask for a location. `Crwa::Native` builds them, and `send_native` mixes them in one message:

```crystal
buttons = [
  Crwa::Native.quick_reply("Yes", "yes"),
  Crwa::Native.url("Docs", "https://crystal-lang.org"),
  Crwa::Native.copy("Copy code", "ABC123"),
  Crwa::Native.phone("Call us", "+595..."),
  Crwa::Native.location("Send location"),
]
client.send_native(jid, "Pick one", buttons, "footer", "Title", "header.jpg")
cr.send(jid, "Pick one", native: buttons, footer: "footer", title: "Title", header: "header.jpg")
```

`title` and the header image are optional, and a message takes 1 to 10 buttons. `Crwa::Native.select("Open", [section])` adds a list as one of the buttons. Only quick replies and list rows come back as taps (`msg.button`); links, copies and calls are handled by the phone.

A carousel is a row of cards, each with its own image, text and buttons:

```crystal
cards = [
  client.carousel_card("Plan A", [Crwa::Native.url("Buy", "https://a.b")], "foot", "Plan A", "a.jpg"),
  client.carousel_card("Plan B", [Crwa::Native.copy("Copy code", "B2")], image: "b.jpg"),
]
client.send_carousel(jid, "Our plans", cards)
```

A carousel takes 1 to 10 cards. Like the buttons above, these are experimental: WhatsApp decides what each client renders.

## Cards

`Crwa::Cards` builds a few message bodies with `ArmBuilder`, and the client sends them.

```crystal
context = Crwa::Cards.channel_context("120363...@newsletter", "My channel")

client.send_card(chat, "Text with a channel header", context)
client.send_channel_card(chat, "Same thing in one call", "120363...@newsletter", "My channel")
client.send_fake_reply(chat, "The answer", "The text shown as quoted", "595...@s.whatsapp.net")
client.send_menu_list(chat, "Pick one", "footer", "Open", sections, "assets/menu.jpg", context)
```

`send_menu_list` takes the same sections as `send_list`, plus an optional image path and context. The limit of 10 rows still applies.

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
client.set_member_add_mode(jid, false)
client.set_join_approval(jid, true)
client.join_requests(jid)
client.answer_join_requests(jid, people, true)
client.set_group_ephemeral(jid, 86_400)
client.set_profile_picture(File.read("group.jpg").to_slice, jid)
```

`set_member_add_mode(jid, false)` lets only admins add people. With join approval on, `join_requests` lists who is waiting and `answer_join_requests` approves or rejects them. The picture is a JPEG, 640x640 works best, and `set_profile_picture` without a JID changes your own.

Channels:

```crystal
client.create_channel("Name", "Description")
client.follow_channel(jid)
client.unfollow_channel(jid)
client.channel_info(key)
```

### Poll votes

Votes are encrypted. crwa keeps the secret of every poll it sends or receives in `<session>.polls` (the last 300) and decrypts the votes for you:

```crystal
client.on_poll_vote do |vote|
  puts "#{vote.voter} voted #{vote.options.join(", ")} on #{vote.id}"  # empty options: the vote was removed
end
```

Votes on polls that were sent before this version, or before the session file existed, cannot be decrypted and are skipped with a warning in the log.

### Status

Statuses go to the people you list, because crwa does not read your address book. Your own account is added for you:

```crystal
people = ["595...@s.whatsapp.net", "595...@s.whatsapp.net"]
client.send_status_text("Good morning", people, "#1B5E20", 2)
client.send_status_media("photo.jpg", people, "caption")
```

To read other people's statuses turn them on, they then arrive through `on_message` with `msg.chat == "status@broadcast"`, so filter with `msg.status?`:

```crystal
client.statuses = true
client.on_message do |msg|
  next unless msg.status?
  client.view_status(msg)
  client.react(msg, "🔥")
end
```

It is off by default because a busy account gets a lot of them.

### Privacy

```crystal
client.privacy_settings                  # {"last" => "all", "profile" => "contacts", ...}
client.set_privacy("last", "contacts")
client.set_default_ephemeral(86_400)    # default timer for new chats, 0 turns it off
```

The names are `last`, `online`, `profile`, `status`, `groupadd`, `readreceipts`, `calladd` and `messages`. Values are `all`, `contacts`, `contact_blacklist`, `none` or `match_last_seen`, depending on the setting.

## Communities

Read only for now. `client.communities` lists the communities the account belongs to, with the groups linked to each one.

```crystal
client.on_connected do
  client.communities.each do |community|
    puts "#{community.name} (#{community.jid}): #{community.groups.size} groups"
  end
end
```

`client.community_info(jid)` reads one community, and `client.community?(jid)` tells you whether a JID is one.

```crystal
community = client.create_community("My community", "What it is about")
group = client.create_community_group(community.jid, "Announcements", ["595...@s.whatsapp.net"])
client.link_group(community.jid, other_group_jid)
client.unlink_group(community.jid, other_group_jid)
```

A community is a group, so `set_subject`, `set_description`, `add_members`, `promote` and `leave_group` work on it too.

## What's new in 2.0

```crystal
c.on_call { |call| c.reject_call(call) if call.offer? }
c.on_revoke { |r| puts r.original.try(&.text) }
c.send_image_url(chat, "https://example.com/a.jpg")
c.send_text_expiring(chat, "bye", 86_400)
c.group_summary("1@g.us")
c.online?("595000000001")
c.set_last_seen("contacts")
msg.image? && msg.mentions?(c.jid)
CR.closest("pign", ["ping", "help"])
```

Set `c.reject_calls = true` to decline calls automatically. `cache_limit` sets how many messages are kept (default 500). URL sends refuse private addresses.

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
cooldown = cr.cooldown(3.seconds)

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

## Examples

Runnable files live in [`examples/`](examples):

| File | What it shows |
| --- | --- |
| `qr.cr` | Connect with a QR code and log messages |
| `pairing.cr` | Connect with a pairing code |
| `commands.cr` | Router, cooldown, `ask` and a help command |
| `buttons.cr` | Buttons, lists and reading the taps |
| `kick.cr` | Removing members from a group |
| `communities.cr` | Listing communities and their groups |
| `android.cr` | The experimental Android profile, QR or pairing code |

```sh
crystal run examples/commands.cr
crystal run examples/pairing.cr -- 595XXXXXXXXX
```

## Project layout

```
src/crwa/
  client/     the Client class, one file per area
  socket/     WebSocket and Noise transport
  wabinary/   binary nodes: encoder, decoder, tokens, stanzas
  proto/      protobuf readers and builders
  signal/     sessions and sender keys
  crypto/     Ed25519, XEdDSA, AES-GCM, HMAC, certificates
  messages/   media, conversion, outgoing rules, buttons, cards, rich messages
  types/      events
  utils/      disk, logging, QR, throttling, LID map
```

## Debugging

Set `CRWA_LOG` to `debug`, `info`, `warn`, `error` or `off`. With `debug` every node going in and out is printed, so remove private data before sharing a log.

```sh
CRWA_LOG=debug crystal run examples/qr.cr
```

## Tests

```sh
crystal spec
crystal build --no-codegen spec/api_check.cr
```

`api_check.cr` calls the public API so the compiler type-checks every method; plain `crystal spec` only compiles what the specs touch. Specs that touch media need FFmpeg.

## License

Copyright (c) 2026 KonataGreed

## Author

Made by [KonataGreed](https://github.com/KonataGreed). Repo: https://github.com/KonataGreed/crwa
