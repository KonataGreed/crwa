# Changelog

## 2.0.1

### Fixed
- Mentions in groups that use LID addresses showed the raw LID number. The group roster now carries each member's phone number, the pairs are saved in `<session>.lids`, and `tag_admins` and `mention_all` mention the phone JID when it is known.

### Added
- `Participant#phone`, `Client#mention_jid` and `Client#mention_text`.

## 2.0.0

### Added
- Calls: `on_call`, `reject_calls=`, `reject_call`, `Crwa::CallEvent`. Call stanzas are acked and still reach `on_node`.
- Message cache: `cache_limit`, `cached_message`, `cache_size`, `clear_cache`. `Revoked#original` and `Edited#before` use it.
- Presence cache: `presence_of`, `online?`, `last_seen`.
- Account: `ping_server`, `uptime`, `blocked?`, `about`, `abouts`, `devices_of`, `privacy` and the setters `set_last_seen`, `set_online_privacy`, `set_profile_photo_privacy`, `set_about_privacy`, `set_read_receipts`, `set_who_can_add_to_groups`, `set_who_can_call`, `set_who_can_message`.
- Messages: `unreact`, `mark_played`, `recording`, `stop_typing`, `send_text_expiring`, `send_forwarded_text`, `send_code`, `send_table`, and `send_image_url`, `send_video_url`, `send_audio_url`, `send_document_url`, `send_sticker_url` (private addresses are refused).
- `Message` helpers: `image?`, `video?`, `audio?`, `sticker?`, `document?`, `location?`, `contact?`, `poll?`, `voice?`, `gif?`, `private?`, `text?`, `quoted?`, `mentions?`, `reply_to?`, `urls`, `words`.
- Groups: `Group` now carries owner, creation time, description, announce, locked, ephemeral and join approval, plus `admins`, `member?`, `admin?`, `owner?`, `size`. Client: `member?`, `bot_admin?`, `refresh_group`, `common_groups`, `tag_admins`, `random_member`, `group_summary`.
- `CR` utilities: `e164`, `mask_phone`, `newsletter?`, `status?`, `jid_kind`, `valid_jid?`, `parse_size`, `parse_bool`, `levenshtein`, `closest`, `wrap`, `table`, `roll`, `choose`, `safe_url?`.
- `Crwa::Fetch`, `Rich.expiring_text`, `Rich.forwarded_text`.

### Changed
- No breaking changes: the new `Group`, `Revoked` and `Edited` fields have defaults.

## 1.7.0

### Added
- `on_poll_vote`: poll votes are decrypted. The secrets of the polls you send or receive are kept in `<session>.polls`.
- Status: `send_status_text`, `send_status_media`, `view_status`, `statuses=` to receive them, and `Message#status?`.
- Communities: `create_community`, `create_community_group`, `link_group` and `unlink_group`.
- `send_message` takes `recipients:` for broadcast chats.
- `Crwa::PollCrypto` and `Rich.status_text`, with specs.

## 1.6.0

### Added
- `Message#kind`, `location`, `contacts`, `poll` and `view_once?`. Locations, contacts and poll creations are now delivered through `on_message`; before they were dropped.
- `Crwa::Content`: the readers behind them, with specs.
- `privacy_settings`, `set_privacy` and `set_default_ephemeral`.

## 1.5.0

### Added
- `Crwa::Native`: builders for native flow buttons (`quick_reply`, `url`, `copy`, `phone`, `location`, `select`) that can be mixed in one message.
- `send_native`, `carousel_card` and `send_carousel`, also as `cr.send(jid, "text", native: buttons)` and `carousel:`.

## 1.4.0

### Added
- `send_view_once`, `send_link_preview`, `send_contacts` and `send_group_invite`.
- `pin_message` and `unpin_message`, also as `cr.send(jid, pin: msg)` and `cr.send(jid, unpin: msg)`.
- `mention_all` tags every member of a group.
- `on_reaction`, `on_revoke` and `on_edit`: reactions, deletes and edits from other people are now delivered as events.
- Groups: `set_member_add_mode`, `set_join_approval`, `join_requests`, `answer_join_requests`, `set_group_ephemeral`.
- `set_profile_picture` for your own picture or a group's.
- `Crwa::Rich`: the pure builders and readers behind these, with specs.

## 1.3.1

### Added
- `Crwa::Cards`: builders made with `ArmBuilder` for a channel forward context, a quote context, a text card and a list with an image header.
- `Client#send_card`, `send_channel_card`, `send_fake_reply`, `send_menu_list` and `build_image_message`.

### Changed
- `Interactive.list_json` is public so the menu can share it.

## 1.3.0

### Added
- `Message#quoted`: the message being replied to, with `id`, `sender`, `text` and `media`.

## 1.2.0

### Fixed
- Signature checks failed for keys whose Edwards sign bit is set. This affected prekeys, pairing and group sender keys.
- A retry receipt without keys blocked the socket reader until the query timed out.
- The binary decoder rejects negative lengths.

### Changed
- Sources are grouped by role: `wabinary`, `proto`, `signal`, `crypto`, `socket`, `client`, `messages`, `types` and `utils`. `require "crwa"` works as before. Code that required internal files by path has to update them.
- `WANode` has its own file, and retries are built with `Crwa.message_stanza`.

## 1.1.0

### Added
- `cr.send(jid, ...)`: one call for every kind of message. Text, mentions, quoted replies, image, video, audio, document, sticker, location, contact, poll, buttons, list, reaction, edit and delete. One content key per call. The `send_*` methods stay.
- `Crwa::Outgoing`: the rules behind `cr.send`, checked before anything reaches the socket. Specced without a connection.
- `Client#communities` and `Client#community_info`: read only. Lists your communities and the groups linked to each one.
- `cr.forward(jid, msg)` and `cr.send(jid, forward: msg)`: resend a message. Text is marked as forwarded; media is downloaded and uploaded again.

## 1.0.0

### Added
- Buttons and lists: `send_buttons`, `send_list`. Taps come back as normal messages with the id in `msg.button`. Experimental.
- `Crwa::Interactive`, the pure protobuf builders behind them, with specs.
- LID support: `LidMap` store, `phone_for`, `lid_for`, `lids`, `fetch_lids`, and 1:1 sends addressed to the LID when it is known.
- Android profile (experimental): `Browsers::ANDROID_PHONE` and `ANDROID_CHROME` now send their OS version in the user agent.
- `examples/` for QR, pairing code, commands, buttons and the Android profile.

### Fixed
- Private messages were rejected with error 479. The encrypted `<to>` nodes were sent twice, once inside `<participants>` and once directly under `<message>`. Groups were not affected.
- README: `on_qr` hands you the raw QR text, use `Crwa::QR.print` to draw it.

### Changed
- Stanza assembly moved to `Crwa.message_stanza` so its layout can be tested.
- Version bumped to 1.0.0.
