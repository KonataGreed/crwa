<div align="center">

# Changelog

![Version](https://img.shields.io/badge/version-2.0.1-blue?style=for-the-badge)
![Crystal](https://img.shields.io/badge/Crystal-000000?style=for-the-badge&logo=crystal&logoColor=white)

</div>

## 2.0.1

**Fixed**
- Mentions in LID groups showed the raw LID number. The roster now keeps each member's phone, so `tag_admins` and `mention_all` mention it when known.

**Added**
- `Participant#phone`, `Client#mention_jid` and `Client#mention_text`.

## 2.0.0

> [!NOTE]
> No breaking changes. New `Group`, `Revoked` and `Edited` fields have defaults.

**Added**
- Calls: `on_call`, `reject_calls=`, `reject_call`, `CallEvent`. Call stanzas are acked and still reach `on_node`.
- Message cache: `cache_limit`, `cached_message`, `cache_size`, `clear_cache`, used by `Revoked#original` and `Edited#before`.
- Presence: `presence_of`, `online?`, `last_seen`.
- Account: `ping_server`, `uptime`, `blocked?`, `about`, `abouts`, `devices_of`, `privacy`.
- Privacy setters: `set_last_seen`, `set_online_privacy`, `set_profile_photo_privacy`, `set_about_privacy`, `set_read_receipts`, `set_who_can_add_to_groups`, `set_who_can_call`, `set_who_can_message`.
- Messages: `unreact`, `mark_played`, `recording`, `stop_typing`, `send_text_expiring`, `send_forwarded_text`, `send_code`, `send_table`.
- URL sends: `send_image_url`, `send_video_url`, `send_audio_url`, `send_document_url`, `send_sticker_url`. Private addresses are refused.
- `Message` helpers: `image?`, `video?`, `audio?`, `sticker?`, `document?`, `location?`, `contact?`, `poll?`, `voice?`, `gif?`, `private?`, `text?`, `quoted?`, `mentions?`, `reply_to?`, `urls`, `words`.
- `Group` data: owner, creation time, description, announce, locked, ephemeral, join approval, `admins`, `member?`, `admin?`, `owner?`, `size`.
- Group methods: `member?`, `bot_admin?`, `refresh_group`, `common_groups`, `tag_admins`, `random_member`, `group_summary`.
- `CR` utilities: `e164`, `mask_phone`, `newsletter?`, `status?`, `jid_kind`, `valid_jid?`, `parse_size`, `parse_bool`, `levenshtein`, `closest`, `wrap`, `table`, `roll`, `choose`, `safe_url?`.
- `Crwa::Fetch`, `Rich.expiring_text`, `Rich.forwarded_text`.

## 1.7.0

**Added**
- `on_poll_vote` decrypts poll votes. Poll secrets are kept in `<session>.polls`.
- Status: `send_status_text`, `send_status_media`, `view_status`, `statuses=`, `Message#status?`.
- Communities: `create_community`, `create_community_group`, `link_group`, `unlink_group`.
- `send_message` takes `recipients:` for broadcast chats.
- `PollCrypto` and `Rich.status_text`, with specs.

## 1.6.0

**Added**
- `Message#kind`, `location`, `contacts`, `poll`, `view_once?`.
- Locations, contacts and polls now arrive in `on_message`. Before, they were dropped.
- `Crwa::Content` with specs.
- `privacy_settings`, `set_privacy`, `set_default_ephemeral`.

## 1.5.0

**Added**
- Native buttons: `quick_reply`, `url`, `copy`, `phone`, `location`, `select`.
- `send_native`, `carousel_card`, `send_carousel`, also through `cr.send`.

## 1.4.0

**Added**
- `send_view_once`, `send_link_preview`, `send_contacts`, `send_group_invite`, `mention_all`.
- `pin_message` and `unpin_message`, also through `cr.send`.
- Events: `on_reaction`, `on_revoke`, `on_edit`.
- Groups: `set_member_add_mode`, `set_join_approval`, `join_requests`, `answer_join_requests`, `set_group_ephemeral`.
- `set_profile_picture` for your account or a group.
- `Crwa::Rich` with specs.

## 1.3.1

**Added**
- `Crwa::Cards`: channel context, quote context, text card and list with image header.
- `send_card`, `send_channel_card`, `send_fake_reply`, `send_menu_list`, `build_image_message`.

**Changed**
- `Interactive.list_json` is now public.

## 1.3.0

**Added**
- `Message#quoted` with `id`, `sender`, `text` and `media`.

## 1.2.0

**Fixed**
- Signature checks failed for keys with the Edwards sign bit set (prekeys, pairing, sender keys).
- A retry receipt without keys blocked the socket reader until timeout.
- The binary decoder now rejects negative lengths.

**Changed**
- Sources are grouped by role. `WANode` has its own file and retries use `Crwa.message_stanza`.

> [!IMPORTANT]
> `require "crwa"` works as before. Code that required internal files by path must be updated.

## 1.1.0

**Added**
- `cr.send(jid, ...)`: one call for every message type. The `send_*` methods stay.
- `Crwa::Outgoing`: checks the rules before anything reaches the socket.
- `communities` and `community_info` (read only).
- `cr.forward(jid, msg)`: text is marked as forwarded, media is uploaded again.

## 1.0.0

**Added**
- `send_buttons` and `send_list`, with taps in `msg.button`.
- LID support: `LidMap`, `phone_for`, `lid_for`, `lids`, `fetch_lids`.
- Android profiles: `ANDROID_PHONE` and `ANDROID_CHROME`.
- `Crwa::Interactive` with specs, and `examples/`.

**Fixed**
- Private messages failed with error 479 because `<to>` nodes were sent twice.
- README: `on_qr` gives raw QR text, draw it with `Crwa::QR.print`.

**Changed**
- Stanza assembly moved to `Crwa.message_stanza`.

> [!WARNING]
> Buttons, lists and Android profiles are experimental.
