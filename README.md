# crwa

WhatsApp Web (multi-device) library for Crystal. Runs fine on Termux.

    require "crwa"

    client = Crwa::Client.new("session.json")
    client.on_pairing_code { |code| puts code }
    client.on_message do |msg|
      client.reply(msg, "pong") if msg.command == "ping"
    end
    client.pair_phone("595...")
    client.connect

## Install

    pkg install crystal shards libqrencode openssl
    shards install

`postinstall` builds `src/crwa/crypto/gcm.c` with `cc`. QR codes need `libqrencode`.

## Client

Sending: `send_text`, `reply`, `reply_quoted`, `send_long`, `send_self`, `broadcast`, `send_mentions`,
`send_location`, `send_contact`, `send_image`, `send_video`, `send_audio`, `send_voice`, `send_gif`,
`send_sticker`, `send_sticker_from`, `send_voice_from`, `send_sound_sticker`, `send_sticker_with_voice`, `send_document`, `send_file`, `send_media`, `send_message` (raw protobuf).

Messages: `edit_message`, `delete_message`, `react`, `mark_read`, `set_ephemeral`.

Receiving: `on_message`, `on_receipt`, `on_presence`, `on_chat_state`, `on_group_event`,
`on_connected`, `on_disconnect`, `on_logged_out`, `on_error`, `on_node`.

Conversation: `wait_for(chat, sender, wait)` and `ask(chat, question, sender, wait)` return the next
message (or nil on timeout) instead of passing it to `on_message`.

Presence: `send_presence`, `subscribe_presence`, `send_chat_state`, `typing`, `say` (reads, types, replies).

Groups: `groups`, `group_info`, `create_group`, `leave_group`, `set_subject`, `set_description`,
`set_announce`, `set_locked`, `update_participants`, `add_members`, `kick`, `promote`, `demote`,
`members`, `admins`, `admin?`, `invite_link`, `revoke_invite_link`, `join_group`, `group_from_link`.

Account: `me`, `connected?`, `browser=`, `set_about`, `profile_picture`, `on_whatsapp`, `block`,
`unblock`, `blocklist`, `logout`, `disconnect`.

Sending to a group is the same as to a chat: `send_text("1234@g.us", "hello")`.
The connection reopens by itself with growing waits and stops on logout or when another client takes the session.

## Messages

`Message#text`, `chat`, `sender`, `time`, `media`, `group?`, `from_me?`, `self_chat?`, plus
`command`, `args`, `number`, `media?`, `broadcast?`, `mentioned_jids`, `age`.

    if media = msg.media
      path = media.save("downloads")
    end

## Stickers and voice

    client.send_sticker(chat, "a.webp")             # ready WebP, animated ones are detected
    client.send_sticker_from(chat, "photo.jpg")     # any image, GIF or video, converted with ffmpeg
    client.send_voice_from(chat, "song.mp3")        # any audio or video, converted to Ogg/Opus
    client.send_sound_sticker(chat, "photo.jpg", "sound.mp3")   # real sound sticker
    client.send_sound_sticker(chat, "a.webp", "sound.mp3", 10, "My pack", "Me")
    client.send_sticker_with_voice(chat, "a.webp", "sound.mp3") # older trick: sticker, then a voice note

`send_sound_sticker` builds the same message WhatsApp does (`audioStickerMessage` wrapping a sticker with
its audio, plus the plain sticker for clients that do not know sound stickers). Both files can be in
any format ffmpeg reads. The audio is cut to `max_seconds` (10 by default, what the app allows) and
`pack` / `author` set the names WhatsApp shows for the sticker. Received sound stickers arrive as stickers.
Conversions need `pkg install ffmpeg`.

## Router, cooldowns, accounts

    router = Crwa::Router.new("!")
    router.command("ping", "p") { |msg, args| client.reply(msg, "pong") }
    router.before { |msg, name| !msg.from_me? }
    router.fallback { |msg, name, args| client.reply(msg, "unknown: #{name}") }
    client.on_message { |msg| router.handle(msg) }

    router.help            # "*Commands*\n• !ping"
    router.command?("ping"); router.remove("p")

    wait = cr.cooldown(5.seconds)
    wait.ready?(msg.sender)
    wait.purge             # drops finished cooldowns

`Crwa::Manager` runs several accounts, one session file each: `add`, `start`, `restore`, `stop`, `remove`, `run`.

## cr.function toolkit

Helpers available anywhere as `cr.<function>`:

- JIDs: `jid`, `jids`, `user`, `device`, `bare`, `phone`, `user?`, `group?`, `lid?`, `broadcast?`, `same_user?`, `valid_phone?`
- Text: `mention`, `mentioned_jids`, `bold`, `italic`, `strike`, `mono`, `code`, `quote`, `bullets`, `numbered`, `pairs`, `truncate`, `chunk`, `urls`
- Commands: `split_args`, `parse_command`
- Numbers and time: `human_size`, `human_duration`, `ago`, `stamp`
- Files: `mime_for`, `extension_for`, `safe_filename`
- Flow: `safe`, `with_retry`, `pause`, `typing_time`, `message_id`, `cooldown`, `throttle`
- More text: `parse_duration` ("1h30m"), `with_commas`, `plural`, `progress_bar`, `strip_format`
- Conversion (needs `ffmpeg`): `to_sticker`, `to_voice`, `ogg_seconds`, `sticker_exif`, `ffmpeg`

## Configuration

`CRWA_LOG=debug|info|warn|error|off` sets the log level. Session files are written atomically with mode 0600.

## Development

    cc -c src/crwa/crypto/gcm.c -o src/crwa/crypto/gcm.o
    crystal build spec/api_check.cr --no-codegen
    crystal spec spec

The first line builds the C helper (`shards install` does it for you in other projects). The second
type-checks the whole API, the third runs the specs. Conversions need `ffmpeg`; their specs are skipped without it.

## Pending

App state (contacts, pins, mutes), history, LID, channels, calls, polls.

## Disclaimer

crwa is an unofficial, independent project. It is not affiliated with or endorsed by WhatsApp or Meta.
Using unofficial clients or automating an account can get it restricted or banned. Use it at your own risk
and respect the WhatsApp terms and other people's privacy.
