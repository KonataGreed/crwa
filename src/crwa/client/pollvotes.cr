require "json"
require "../messages/pollvote"

module Crwa
  record PollInfo, secret : Bytes, creator : String, name : String, options : Array(String)
  record PollVote, id : String, chat : String, voter : String, options : Array(String), time : Time do
    def removed? : Bool
      options.empty?
    end
  end

  class Client
    POLL_LIMIT = 300

    @polls : Hash(String, PollInfo)?
    @on_poll_vote : (PollVote ->)?

    def on_poll_vote(&block : PollVote ->)
      @on_poll_vote = block
    end

    private def polls : Hash(String, PollInfo)
      @polls ||= load_polls
    end

    private def load_polls : Hash(String, PollInfo)
      list = {} of String => PollInfo
      path = "#{@session}.polls"
      return list unless File.exists?(path)
      JSON.parse(File.read(path)).as_h.each do |id, data|
        list[id] = PollInfo.new(data["secret"].as_s.hexbytes, data["creator"].as_s, data["name"].as_s,
          data["options"].as_a.map(&.as_s))
      end
      list
    rescue
      {} of String => PollInfo
    end

    private def save_polls
      json = JSON.build do |j|
        j.object do
          polls.each do |id, info|
            j.field id do
              j.object do
                j.field "secret", info.secret.hexstring
                j.field "creator", info.creator
                j.field "name", info.name
                j.field "options" do
                  j.array { info.options.each { |option| j.string option } }
                end
              end
            end
          end
        end
      end
      Disk.write("#{@session}.polls", json)
    rescue ex
      Trace.warn "could not save polls: #{ex.message}"
    end

    private def remember_poll(id : String, secret : Bytes, creator : String, name : String, options : Array(String))
      polls[id] = PollInfo.new(secret, creator, name, options)
      polls.shift if polls.size > POLL_LIMIT
      save_polls
    end

    private def remember_incoming_poll(id : String, sender : String, msg : Hash(Int32, Bytes), poll : Poll?)
      return unless poll
      secret = msg[35]?.try { |raw| Arm.decode(raw)[3]? } || return
      remember_poll(id, secret, CR.bare(sender), poll.name, poll.options)
    rescue
    end

    private def identity_forms(jid : String) : Array(String)
      bare = CR.bare(jid)
      forms = [bare] of String
      lid_map[bare]?.try { |other| forms << other }
      if mine?(bare)
        forms << CR.bare(@jid)
        forms << CR.bare(@lid) unless @lid.empty?
      end
      forms.uniq
    end

    private def decrypt_vote(info : PollInfo, poll_id : String, sender : String, payload : Bytes, iv : Bytes) : Array(Bytes)?
      identity_forms(info.creator).each do |creator|
        identity_forms(sender).each do |voter|
          begin
            return PollCrypto.decrypt(info.secret, poll_id, creator, voter, payload, iv)
          rescue
          end
        end
      end
      nil
    end

    private def emit_poll_vote(node : WANode, raw : Bytes) : Bool
      update = Arm.fields(raw)
      key_raw = update[1]?.try(&.as?(Bytes)) || return true
      enc_raw = update[2]?.try(&.as?(Bytes)) || return true
      key = Rich.read_key(key_raw)
      enc = Arm.decode(enc_raw)
      payload = enc[1]? || return true
      iv = enc[2]? || return true

      info = polls[key.id]?
      unless info
        Trace.warn "vote for a poll we do not know: #{key.id}"
        return true
      end
      chat, sender, _, time = event_origin(node)
      hashes = decrypt_vote(info, key.id, sender, payload, iv)
      unless hashes
        Trace.warn "could not decrypt a vote on #{key.id}"
        return true
      end
      vote = PollVote.new(key.id, chat, sender, PollCrypto.names(hashes, info.options), time)
      dispatch("on_poll_vote") { @on_poll_vote.try &.call(vote) }
      true
    end
  end
end
