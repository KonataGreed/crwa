require "../src/crwa"

c = Crwa::Client.new("api_check.json")
c.browser = Crwa::Browsers::ANDROID_CHROME
c.push_name = "check"
c.pair_phone("595000000000")
c.on_qr { |qr| puts qr }
c.on_pairing_code { |code| puts code }
c.on_connected { puts "up" }
c.on_logged_out { puts "out" }
c.on_disconnect { |reason| puts reason }
c.on_error { |ex| puts ex.message }
c.on_node { |node| puts node.tag }
c.on_receipt { |r| puts r.ids.size, r.type }
c.on_presence { |p| puts p.jid, p.online, p.last_seen }
c.on_chat_state { |s| puts s.chat, s.state }
c.on_group_event { |e| puts e.group, e.action, e.participants.size, e.actor, e.detail }

router = Crwa::Router.new("!")
router.command("ping", "p") { |msg, args| c.reply(msg, args.join(" ")) }
router.before { |msg, name| !msg.text.empty? && !name.empty? }
router.fallback { |msg, name, args| puts msg.id, name, args.size }
cooldown = cr.cooldown(3.seconds)

c.on_message do |msg|
  puts msg.id, msg.chat, msg.sender, msg.text, msg.time, msg.number, msg.age
  puts msg.command, msg.args, msg.mentioned_jids, msg.group?, msg.broadcast?, msg.media?
  puts msg.from_me?, msg.self_chat?
  puts msg.button
  puts msg.kind, msg.view_once?, msg.poll.try(&.name), msg.contacts.size
  msg.location.try { |l| puts l.latitude, l.longitude, l.name, l.address }
  next if router.handle(msg)
  next unless cooldown.ready?(msg.sender)
  msg.media.try do |m|
    puts m.kind, m.voice?, m.gif?, m.animated?, m.extension, m.save("downloads"), m.download.size
  end
  c.reply(msg, cr.bold("hi"))
  c.say(msg, "hi")
  c.reply_quoted(msg, "hi")
  c.react(msg, "ok")
  c.mark_read(msg)
end

chat = "595000000000"
group = "123@g.us"
c.send_text(chat, "hi")
c.send_long(chat, "long", 100, 1.second)
c.send_self("note")
c.broadcast([chat], "hi", 2.seconds)
c.send_message(chat, Bytes.empty, "text", nil, {} of String => String)
c.send_mentions(group, "@1", ["1"])
c.send_location(chat, 1.0, 2.0, "name", "address")
c.send_contact(chat, "name", "595000000000")
c.send_image(chat, "a.jpg", "caption")
c.send_video(chat, "a.mp4", "caption")
c.send_audio(chat, "a.mp3", true)
c.send_document(chat, "a.pdf", "caption")
c.send_file(chat, "a.png", "caption", :image, false, false)
c.send_media(chat, Bytes.empty, "image/png", "caption", :image, "a.png", false, false, false)
c.send_media_ex(chat, Bytes.empty, "image/png", :image)
c.send_gif(chat, "a.mp4", "caption")
c.send_voice(chat, "a.ogg")
c.send_sticker(chat, "a.webp")
c.send_sticker_from(chat, "a.png")
c.send_voice_from(chat, "a.mp3")
c.send_sound_sticker(chat, "a.webp", "a.mp3", 10, "pack", "author", true)
c.send_sound_sticker(chat, "a.png", "a.mp3")
c.send_sound_sticker_data(chat, Bytes.empty, Bytes.empty, true)
puts c.send_sticker_with_voice(chat, "a.webp", "a.mp3", 1.second)
c.edit_message(chat, "id", "new")
c.delete_message(group, "id", "1@s.whatsapp.net")
c.react(chat, "id", "ok", false, nil)
c.mark_read(chat, ["id"], nil)
c.send_presence(true)
c.subscribe_presence(chat)
c.send_chat_state(chat, "composing", false)
c.typing(chat, 1.second)
c.set_ephemeral(chat, 0)

c.groups.each { |g| puts g.jid, g.subject, g.participants.size }
info = c.group_info(group)
puts info.participants.first.jid, info.participants.first.admin
c.create_group("subject", ["1"])
c.leave_group(group)
c.set_subject(group, "subject")
c.set_description(group, "description")
c.set_announce(group, true)
c.set_locked(group, true)
c.update_participants(group, "add", ["1"])
c.add_members(group, ["1"])
c.kick(group, ["1"])
c.promote(group, ["1"])
c.demote(group, ["1"])
puts c.members(group), c.admins(group), c.admin?(group, "1")
puts c.invite_link(group), c.revoke_invite_link(group), c.join_group("link"), c.group_from_link("link").subject

puts c.on_whatsapp(["1"]), c.on_whatsapp?("1")
puts c.profile_picture(chat, true)
puts c.blocklist
c.block(chat)
c.unblock(chat)
c.set_about("about")

answer = c.ask(chat, "name?", chat, 10.seconds)
puts answer.try(&.text)
puts c.wait_for(chat, nil, 5.seconds).try(&.text)

puts c.me, c.connected?, c.browser_id, c.browser_name
puts Crwa::VERSION

manager = Crwa::Manager.new("sessions")
bot = manager.add("a", "595000000000", Crwa::Browsers::CHROME)
manager.start("a")
manager.restore { |name, client| puts name, client.me }
puts manager.path("a"), manager.bots.size
manager.stop("a")
manager.remove("a")

puts Crwa::QR.print("data")
Crwa::Trace.info("trace")
Crwa::Throttle.new(1.second).wait

puts cr.jid("1"), cr.jids(["1"]), cr.user("1@s.whatsapp.net"), cr.device("1:2@s.whatsapp.net")
puts cr.bare("1:2@s.whatsapp.net"), cr.phone("1@s.whatsapp.net"), cr.user?("1"), cr.group?("1"), cr.lid?("1")
puts cr.broadcast?("1"), cr.same_user?("1", "2"), cr.valid_phone?("1"), cr.mention("1")
puts cr.bold("a"), cr.italic("a"), cr.strike("a"), cr.mono("a"), cr.code("a"), cr.quote("a")
puts cr.bullets(["a"]), cr.numbered(["a"]), cr.pairs({"a" => "b"}), cr.truncate("abc", 2)
puts cr.chunk("abc", 2), cr.urls("a"), cr.split_args("a b"), cr.parse_command("!a")
puts cr.human_size(1), cr.human_duration(1.second), cr.ago(Time.utc), cr.stamp
puts cr.mime_for("a.png"), cr.extension_for("image/png"), cr.safe_filename("a"), cr.message_id
puts cr.safe(1) { 2 }, cr.with_retry(2, 1.second) { 3 }, cr.typing_time("abc")
cr.pause(0.1, 0.2)
cr.throttle(1.second).wait
puts cr.parse_duration("1h"), cr.with_commas(1000), cr.plural(2, "a"), cr.progress_bar(0.5), cr.strip_format("*a*")
puts cr.to_sticker("a.png", "a.webp"), cr.to_voice("a.mp3", "a.ogg"), cr.to_voice("a.mp3", "a.ogg", 5)
puts cr.ogg_seconds(Bytes.empty), cr.sticker_exif(Bytes.empty, "pack", "author").size
cr.ffmpeg(["-version"])
puts cooldown.purge, cooldown.size
puts router.command?("ping"), router.remove("p"), router.help

c.disconnect
c.logout
c.connect
manager.run

c.send_poll("1", "q", ["a", "b"], 1)
c.send_buttons("1", "pick", {"a" => "A", "b" => "B"}, "footer")
c.send_buttons("1", "pick", [Crwa::Button.new("a", "A")])
c.send_list("1", "title", "text", "open", [Crwa::ListSection.new("s", [Crwa::ListRow.new("r", "Row", "desc")])], "footer")
c.send_pb("1") { |m| m.str(1, "x") }
c.send_pb("1", cr.pb({1 => "x"}))
c.lid_for("595000000000")
c.phone_for("1@lid")
c.lids
c.fetch_lids(["595000000000"])
c.follow_channel("1@newsletter")
c.unfollow_channel("1@newsletter")
c.channel_info("1@newsletter")
c.create_channel("n", "d")
c.channel?("1@newsletter")

c.history = true
c.name_for("595000000000")
c.on_history do |h|
  puts h.kind, h.progress, h.names.size
  h.chats.each do |chat|
    puts chat.id
    chat.messages.each { |m| puts m.id, m.chat, m.sender, m.from_me, m.text, m.time, m.media.try(&.kind) }
  end
end

sent_ref = Crwa::Message.new("3EB0TEST", chat, chat, false, false, "hi", nil, Time.utc)
c.send(chat, "hi")
c.send(chat, "hi", mentions: [chat])
c.send(chat, "hi", quoted: sent_ref)
c.send(chat, "caption", image: "a.jpg")
c.send(chat, image: "a.jpg", caption: "cap")
c.send(chat, video: "a.mp4", gif: true)
c.send(chat, audio: "a.ogg", voice: true)
c.send(chat, document: "a.pdf", caption: "cap")
c.send(chat, sticker: "a.webp")
c.send(chat, sticker: "a.png")
c.send(chat, location: {1.0, 2.0}, name: "n", address: "a")
c.send(chat, contact: "595000000000", name: "n")
c.send(chat, poll: "p", choices: ["a", "b"], selectable: 1)
c.send(chat, "body", buttons: {"a" => "A"}, footer: "f")
c.send(chat, "body", title: "t", button: "b", list: [Crwa::ListSection.new("S", [Crwa::ListRow.new("r", "R")])], footer: "f")
c.send(chat, react: "🔥", on: sent_ref)
c.send(chat, "new", edit: sent_ref)
c.send(chat, delete: sent_ref)
c.forward(chat, sent_ref)
c.send(chat, forward: sent_ref)
c.send(chat, "body", native: [Crwa::Native.quick_reply("A", "a"), Crwa::Native.url("U", "https://a.b")], footer: "f", title: "t", header: "a.jpg")
c.send(chat, "look", carousel: [Crwa::CarouselCard.new("one", [Crwa::Native.copy("C", "x")])], footer: "f")
c.send_native(chat, "body", [Crwa::Native.phone("Call", "+595000000000"), Crwa::Native.location, Crwa::Native.select("Open", [Crwa::ListSection.new("S", [Crwa::ListRow.new("r", "R")])])], "f", "t", "a.jpg")
c.send_carousel(chat, "look", [c.carousel_card("one", [Crwa::Native.url("U", "https://a.b")], "f", "t", "a.jpg")], "f")
c.send(chat, pin: sent_ref)
c.privacy_settings
c.on_poll_vote { |v| puts v.id, v.chat, v.voter, v.options, v.time, v.removed? }
c.statuses = true
c.send_status_text("hello", ["595000000001"], "#112233", 2)
c.send_status_media("a.jpg", ["595000000001"], "cap")
c.view_status(sent_ref) if sent_ref.status?
c.create_community("Community", "About")
c.create_community_group("1@g.us", "Announcements", ["595000000001"])
c.link_group("1@g.us", "2@g.us")
c.unlink_group("1@g.us", "2@g.us")
c.set_privacy("last", "contacts")
c.set_default_ephemeral(86_400)
c.send(chat, pin: sent_ref, duration: 86_400)
c.send(chat, unpin: sent_ref)

c.on_reaction { |r| puts r.id, r.chat, r.sender, r.emoji, r.from_me, r.time, r.removed? }
c.on_revoke { |r| puts r.id, r.chat, r.sender, r.time }
c.on_edit { |e| puts e.id, e.chat, e.sender, e.text, e.time }
c.send_view_once(chat, "a.jpg", "cap")
c.send_link_preview(chat, "see https://a.b", "https://a.b", "Title", "Desc", "thumb.jpg")
c.send_contacts(chat, [{"Ana", "595000000001"}, {"Bob", "595000000002"}])
c.send_group_invite(chat, "1@g.us", "Group", "join us")
c.pin_message(sent_ref)
c.pin_message(chat, "ID", false, nil, Crwa::Rich::PIN_DAY)
c.unpin_message(sent_ref)
c.unpin_message(chat, "ID")
c.mention_all("1@g.us", "hey")
c.set_member_add_mode("1@g.us", false)
c.set_join_approval("1@g.us", true)
c.join_requests("1@g.us")
c.answer_join_requests("1@g.us", ["595000000001"], true)
c.set_group_ephemeral("1@g.us", 86_400)
c.set_profile_picture(Bytes.new(4), "1@g.us")
c.on_call { |call| call.offer? }
c.reject_calls = true
c.reject_call("ID", "595000000001@s.whatsapp.net")
c.on_revoke { |r| r.original }
c.on_edit { |e| e.before }
c.cache_limit = 100
c.cached_message(chat, "ID")
c.cache_size
c.clear_cache
c.ping_server
c.uptime
c.blocked?("595000000001")
c.about("595000000001")
c.abouts(["595000000001"])
c.devices_of("595000000001")
c.presence_of("595000000001")
c.online?("595000000001")
c.last_seen("595000000001")
c.privacy("last")
c.set_last_seen("contacts")
c.set_online_privacy("all")
c.set_profile_photo_privacy("contacts")
c.set_about_privacy("contacts")
c.set_read_receipts(true)
c.set_who_can_add_to_groups("contacts")
c.set_who_can_call("all")
c.set_who_can_message("all")
c.unreact(sent_ref)
c.mark_played(sent_ref)
c.recording(chat)
c.stop_typing(chat)
c.send_text_expiring(chat, "x", 86_400)
c.send_forwarded_text(chat, "x", 2)
c.send_code(chat, "Your code", "1234")
c.send_table(chat, ["a", "b"], [["1", "2"]])
c.send_image_url(chat, "https://a.b/i.jpg")
c.send_video_url(chat, "https://a.b/v.mp4")
c.send_audio_url(chat, "https://a.b/a.mp3")
c.send_document_url(chat, "https://a.b/d.pdf")
c.send_sticker_url(chat, "https://a.b/s.webp")
c.member?("1@g.us", "595000000001")
c.bot_admin?("1@g.us")
c.refresh_group("1@g.us")
c.common_groups("595000000001")
c.tag_admins("1@g.us", "hey")
c.mention_jid("1@lid")
c.mention_text("1@lid")
c.random_member("1@g.us")
c.group_summary("1@g.us")
