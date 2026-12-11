# crwa

WhatsApp Web (multi-device) library for Crystal. Pure Crystal QR and AES-GCM without C helpers or `libqrencode`.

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

## Setup & configuration

```sh
pkg install crystal shards
shards install
```

* **Pure Crystal:** QR generation and AES-GCM use Crystal and its built-in OpenSSL (`ffmpeg` optional for stickers/voice: `pkg install ffmpeg`).
* **Logging & sessions:** Set `CRWA_LOG=debug|info|warn|error|off`. Session files are written atomically (`0600`).

## Client API

| Area | Methods & handlers |
| :--- | :--- |
| **Send** | `send_text`, `reply`, `reply_quoted`, `send_long`, `send_self`, `broadcast`, `send_mentions`, `send_location`, `send_contact`, `send_poll`, `send_pb`, `send_message` |
| **Media & stickers** | `send_image`, `send_video`, `send_audio`, `send_voice`, `send_gif`, `send_sticker`, `send_sticker_from`, `send_voice_from`, `send_sound_sticker`, `send_sticker_with_voice`, `send_document`, `send_file`, `send_media` |
| **Messages** | `edit_message`, `delete_message`, `react`, `mark_read`, `set_ephemeral` |
| **Listeners** | `on_message`, `on_receipt`, `on_presence`, `on_chat_state`, `on_group_event`, `on_connected`, `on_disconnect`, `on_logged_out`, `on_error`, `on_node` |
| **Chat & presence** | `wait_for(chat, sender, wait)`, `ask(chat, question, sender, wait)`, `send_presence`, `subscribe_presence`, `send_chat_state`, `typing`, `say` |
| **Groups** | `groups`, `group_info`, `create_group`, `leave_group`, `set_subject`, `set_description`, `set_announce`, `set_locked`, `update_participants`, `add_members`, `kick`, `promote`, `demote`, `members`, `admins`, `admin?`, `invite_link`, `revoke_invite_link`, `join_group`, `group_from_link` |
| **Channels** | `follow_channel`, `unfollow_channel`, `channel_info`, `create_channel` (`...@newsletter` JIDs) |
| **LID & account** | `lid_for(phone)`, `phone_for(lid)`, `lids`, `fetch_lids`, `me`, `connected?`, `browser=`, `set_about`, `profile_picture`, `on_whatsapp`, `block`, `unblock`, `blocklist`, `logout`, `disconnect` |

Auto-reconnects with backoff and stops on logout or when another client takes over the session.

## Messages, stickers & voice

Fields on incoming messages: `Message#text`, `chat`, `sender`, `time`, `media`, `group?`, `from_me?`, `self_chat?`, `command`, `args`, `number`, `media?`, `broadcast?`, `mentioned_jids`, and `age`. Save media with `media.save("downloads")`.

* `send_sticker(chat, "a.webp")` detects animated WebP automatically.
* `send_sticker_from` and `send_voice_from` convert inputs via `ffmpeg` (voice outputs Ogg/Opus).
* `send_sound_sticker(chat, media, audio, max_seconds = 10, pack = nil, author = nil)` builds `audioStickerMessage` plus a plain sticker fallback and trims audio to `max_seconds`.
* `send_sticker_with_voice` sends a sticker followed by a voice message.

## Routing, manager & custom protobufs

* **Router & limits:** `Crwa::Router` (`command`, `before`, `fallback`, `help`, `command?`, `remove`) with `cr.cooldown(...)` and `cr.throttle(...)`.
* **Manager:** `Crwa::Manager` handles multi-session lifecycles (`add`, `start`, `restore`, `stop`, `remove`, `run`).
* **Channels note:** Channel calls rely on query ID constants (`MEX_FOLLOW` and peers) that Meta updates periodically.
* **Protobufs & polls:** Use `cr.pb` (`int`, `sint`, `bool`, `str`, `bytes`, `msg`, `double`, `float`, `fixed32`, `fixed64`, `packed`, `put`, or nested hashes), inspect with `cr.unpb(bytes)`, and send polls with `send_poll(chat, question, options, max_selectable)`.
* **`cr` toolkit:** Helpers for JIDs, text/formatting, commands, size/time, files, flow, protobufs, and `ffmpeg` (`to_sticker`, `to_voice`, `ogg_seconds`, `sticker_exif`, `ffmpeg`).

## Tests, pending & disclaimer

```sh
crystal build spec/api_check.cr --no-codegen
crystal spec spec
```

Specs requiring `ffmpeg` skip when `ffmpeg` is missing.

**Pending:** App state (contacts, pins, mutes), older history requests, poll votes, channel media, and calls.

> **Disclaimer:** `crwa` is an independent, unofficial project and is not affiliated with or endorsed by WhatsApp or Meta. Automating accounts or using unofficial clients carries ban or restriction risks; use it responsibly and respect WhatsApp terms and privacy.
