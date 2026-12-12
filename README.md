<div align="center">

# crwa

A WhatsApp Web (multi-device) library for Crystal.

![Crystal](https://img.shields.io/badge/Crystal-%3E%3D%201.0-000000?style=for-the-badge&logo=crystal&logoColor=white)
![Version](https://img.shields.io/badge/version-2.0.1-blue?style=for-the-badge)
![Code size](https://img.shields.io/github/languages/code-size/KonataGreed/crwa?style=for-the-badge)
![License](https://img.shields.io/badge/license-MIT-green?style=for-the-badge)

</div>

It connects over a plain WebSocket. No browser, no Node, no headless Chrome.

> [!CAUTION]
> Not affiliated with or endorsed by WhatsApp or its subsidiaries. Please don't use it for stalkerware, bulk or automated messaging.

## Install

```yaml
dependencies:
  crwa:
    github: KonataGreed/crwa
```

```sh
shards install
```

On Termux, first run `pkg install crystal shards ffmpeg`.

> [!NOTE]
> OpenSSL is required. FFmpeg is optional, for stickers and voice notes.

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

Scan the QR in **WhatsApp > Linked devices**. The next run connects on its own.

## Connecting

**Pairing code** (country code and number, digits only):

```crystal
client.on_pairing_code { |code| puts code }
client.pair_phone("595...")
client.connect
```

**Browser profile** (set it before connecting):

```crystal
client.browser = Crwa::Browsers::FIREFOX
```

Options: `CHROME` (default), `FIREFOX`, `ANDROID_CHROME`, `ANDROID_PHONE`.

> [!WARNING]
> Android profiles are experimental. Try them with a number you can afford to lose.

## Sessions

crwa saves `.prekeys`, `.signal`, `.senderkeys`, `.account`, `.lids` and `.polls` files next to your session.

> [!IMPORTANT]
> Back them up together and never commit them to git.

The Noise certificate is checked on every connection. A bad leaf signature only warns; set `Crwa::Cert.strict = true` to make it fatal.

## LID addresses

Some contacts appear as `@lid` instead of a phone number. Replying to `msg.chat` works either way.

```crystal
client.phone_for("1234@lid")
client.lid_for("595...")
client.lids
client.fetch_lids(["595..."])
```

## Events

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
client.on_reaction { |r| puts r.emoji unless r.removed? }
client.on_revoke { |r| puts r.id }
client.on_edit { |e| puts e.text }
client.on_call { |call| client.reject_call(call) if call.offer? }
client.on_poll_vote { |vote| puts vote.options.join(", ") }
```

`on_node` gives you every raw node. `client.reject_calls = true` declines calls automatically.

## Sending messages

One method, one content key. It returns the message id.

```crystal
cr.send(jid, "Hello")
cr.send(jid, "Hello", quoted: msg)
cr.send(jid, "Hi @595...", mentions: ["595...@s.whatsapp.net"])
cr.send(jid, image: "photo.jpg", caption: "Sunset")
cr.send(jid, video: "clip.mp4", gif: true)
cr.send(jid, audio: "note.ogg", voice: true)
cr.send(jid, document: "file.pdf", caption: "Invoice")
cr.send(jid, sticker: "sticker.webp")
cr.send(jid, location: {-25.28, -57.63}, name: "Asuncion")
cr.send(jid, contact: "595...", name: "John")
cr.send(jid, poll: "Pizza?", choices: ["Yes", "No"], selectable: 1)
cr.send(jid, react: "🔥", on: msg)
cr.send(jid, "Fixed text", edit: msg)
cr.send(jid, delete: msg)
cr.send(jid, forward: msg)
cr.send(jid, pin: msg, duration: 86_400)
cr.send(jid, unpin: msg)
```

The `send_*` methods also work:

```crystal
client.send_view_once(jid, "photo.jpg", "caption")
client.send_sticker_from(jid, "image.png")
client.send_sound_sticker(jid, "cat.png", "meow.mp3", max_seconds: 5)
client.send_contacts(jid, [{"Ana", "595..."}, {"Bob", "595..."}])
client.send_group_invite(jid, group_jid, "Group name", "Join us")
client.send_image_url(jid, "https://example.com/a.jpg")
client.send_text_expiring(jid, "bye", 86_400)
client.mention_all(group_jid, "Meeting at 5")
client.mark_read(msg)
client.send_presence(true)
client.send_chat_state(jid, "composing")
```

`msg.kind` tells you what arrived: text, image, video, audio, document, sticker, location, live location, contact, poll or interactive.

## Buttons and lists

> [!WARNING]
> Experimental. WhatsApp decides what each device shows.

```crystal
client.send_buttons(jid, "What now?", {"ping" => "Ping"}, "footer")

drinks = Crwa::ListSection.new("Drinks", [Crwa::ListRow.new("tea", "Tea")])
client.send_list(jid, "Menu", "Pick something", "Open", [drinks])
```

Up to 3 buttons or 10 rows. Taps arrive in `msg.button`.

**Native buttons and carousel:**

```crystal
buttons = [
  Crwa::Native.url("Docs", "https://crystal-lang.org"),
  Crwa::Native.copy("Copy code", "ABC123"),
]
client.send_native(jid, "Pick one", buttons, "footer", "Title", "header.jpg")

cards = [client.carousel_card("Plan A", buttons, "foot", "Plan A", "a.jpg")]
client.send_carousel(jid, "Our plans", cards)
```

## Cards

```crystal
context = Crwa::Cards.channel_context("120363...@newsletter", "My channel")

client.send_card(chat, "Text with a channel header", context)
client.send_fake_reply(chat, "The answer", "Quoted text", "595...@s.whatsapp.net")
client.send_menu_list(chat, "Pick one", "footer", "Open", sections, "assets/menu.jpg", context)
```

## Groups

```crystal
client.create_group("My group", ["595...@s.whatsapp.net"])
client.group_info(jid)
client.add_members(jid, people)
client.kick(jid, people)
client.promote(jid, people)
client.demote(jid, people)
client.set_subject(jid, "New name")
client.set_announce(jid, true)
client.invite_link(jid)
client.join_group(link)
client.leave_group(jid)
client.set_join_approval(jid, true)
client.join_requests(jid)
client.answer_join_requests(jid, people, true)
```

## Channels and communities

```crystal
client.create_channel("Name", "Description")
client.follow_channel(jid)
client.channel_info(key)

client.communities
client.create_community("My community", "About")
client.link_group(community_jid, group_jid)
client.unlink_group(community_jid, group_jid)
```

## Status and privacy

```crystal
client.send_status_text("Good morning", people, "#1B5E20", 2)
client.send_status_media("photo.jpg", people, "caption")
client.statuses = true

client.privacy_settings
client.set_privacy("last", "contacts")
client.set_default_ephemeral(86_400)
```

> [!NOTE]
> Reading statuses is off by default. When on, filter them with `msg.status?`.

## Commands

```crystal
router = Crwa::Router.new("!")
router.command("ping", "p") { |msg, args| client.reply(msg, "pong") }
client.on_message { |msg| router.handle(msg) }

answer = client.ask(msg.chat, "What's your name?", msg.sender, 30.seconds)
cooldown = cr.cooldown(3.seconds)
```

## Multiple sessions

```crystal
bots = Crwa::Manager.new("sessions")
bots.add("main", "595...")
bots.start("main")
bots.run
```

## Examples

| File | What it shows |
| --- | --- |
| [`qr.cr`](examples/qr.cr) | QR login |
| [`pairing.cr`](examples/pairing.cr) | Pairing code |
| [`commands.cr`](examples/commands.cr) | Router and cooldown |
| [`buttons.cr`](examples/buttons.cr) | Buttons and lists |
| [`kick.cr`](examples/kick.cr) | Removing members |
| [`communities.cr`](examples/communities.cr) | Communities |
| [`android.cr`](examples/android.cr) | Android profile |

## Debugging and tests

```sh
CRWA_LOG=debug crystal run examples/qr.cr
crystal spec
crystal build --no-codegen spec/api_check.cr
```

> [!TIP]
> Debug logs include private data. Clean them before sharing.

---

<div align="center">

MIT License · Made by [KonataGreed](https://github.com/KonataGreed)

</div>
