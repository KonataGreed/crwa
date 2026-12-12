require "./utils/disk"
require "./cr"
require "./utils/trace"
require "./socket/socket"
require "./socket/noise"
require "./socket/noisesocket"
require "./crypto/crypto"
require "./proto/arm"
require "./proto/builder"
require "./proto/clientpayload"
require "./crypto/xeddsa"
require "./crypto/cert"
require "./wabinary/decoder"
require "random/secure"
require "compress/zlib"
require "base64"
require "json"
require "./signal/store"
require "./signal/senderkey"
require "openssl/cipher"

module Crwa
  class Client
    ALPHABET = "123456789ABCDEFGHJKLMNPQRSTVWXYZ"
    SERVER = "@s.whatsapp.net"

    @ns : NoiseSocket?
    @eph_priv : Bytes
    @eph_pub : Bytes
    @noise_priv : Bytes
    @noise_pub : Bytes
    @identity_priv : Bytes
    @identity_pub : Bytes
    @skey_pub : Bytes
    @link_priv : Bytes
    @link_pub : Bytes
    @adv_secret : Bytes
    @nh : Noise
    @sock : Socket?
    @on_qr : (String ->)?
    @on_code : (String ->)?
    @phone : String?
    @code = ""
    @code_iq = ""
    @ref = Bytes.empty

    @on_connected : (->)?
    @on_logged_out : (->)?
    @on_node : (WANode ->)?

    @skey_priv : Bytes = Bytes.empty
    @regid : Bytes = Bytes.empty
    @jid = ""
    @uploaded = false
    @next_prekey = 1_u32
    @reconnect = false
    @stopped = false
    @logged_out = false
    @backoff = 1

    property push_name = ""

    def initialize(@session : String = "crwa/session.json")
      Dir.mkdir_p(File.dirname(@session))
      @eph_priv, @eph_pub = keypair
      @link_priv, @link_pub = keypair
      if File.exists?(@session)
        j = JSON.parse(File.read(@session))
        load = ->(k : String) { Base64.decode(j[k].as_s) }
        @noise_priv = load.call("noise_priv")
        @identity_priv = load.call("identity_priv")
        @skey_priv = load.call("skey_priv")
        @regid = load.call("regid")
        @adv_secret = load.call("adv_secret")
        @jid = j["jid"].as_s
        @uploaded = j["uploaded"].as_bool
        @next_prekey = j["next_prekey"]?.try(&.as_i64.to_u32) || 1_u32
      else
        @noise_priv, _ = keypair
        @identity_priv, _ = keypair
        @skey_priv, _ = keypair
        @regid = Random::Secure.random_bytes(4)
        @adv_secret = Random::Secure.random_bytes(32)
      end
      @noise_pub = Crypto.x25519_public(@noise_priv)
      @identity_pub = Crypto.x25519_public(@identity_priv)
      @skey_pub = Crypto.x25519_public(@skey_priv)
      @nh = Noise.new(Noise::PATTERN, Socket::CONN_HEADER)
    end

    private def save
      data = {
        "noise_priv" => Base64.strict_encode(@noise_priv),
        "identity_priv" => Base64.strict_encode(@identity_priv),
        "skey_priv" => Base64.strict_encode(@skey_priv),
        "regid" => Base64.strict_encode(@regid),
        "adv_secret" => Base64.strict_encode(@adv_secret),
        "jid" => @jid,
        "uploaded" => @uploaded,
        "next_prekey" => @next_prekey,
      }
      Disk.write(@session, data.to_json)
    end

    def on_connected(&block : ->)
      @on_connected = block
    end

    def on_logged_out(&block : ->)
      @on_logged_out = block
    end

    def on_node(&block : WANode ->)
      @on_node = block
    end

    @lid = ""
    @store : SignalStore?
    @sender_keys : SenderKeyStore?

    def on_qr(&block : String ->)
      @on_qr = block
    end

    def on_pairing_code(&block : String ->)
      @on_code = block
    end

    def pair_phone(phone : String)
      @phone = phone.gsub(/\D/, "")
    end

    def connect
      @stopped = false
      @logged_out = false
      until @stopped || @logged_out
        @reconnect = false
        @ns = nil
        @eph_priv, @eph_pub = keypair
        @nh = Noise.new(Noise::PATTERN, Socket::CONN_HEADER)
        @nh.authenticate(@eph_pub)
        begin
          sock = Socket.new
          @sock = sock
          sock.on_binary do |frame|
            begin
              data = frame[3, frame.size - 3]
              @ns ? handle_data(data) : handshake(data)
            rescue ex
              Trace.error("FAIL #{ex.message}"); Trace.debug(ex.inspect_with_backtrace)
              sock.close unless @ns
            end
          end
          sock.on_close { |code, reason| @on_disconnect.try &.call("#{code} #{reason}") }
          sock.send_client_hello(@eph_pub)
          sock.run
        rescue ex
          Trace.warn "Connection closed: #{ex.message}"
        end
        break if @stopped || @logged_out
        Trace.info "Reconnecting..."
        delay = @reconnect ? 1 : @backoff
        sleep (delay * (1.0 + rand * 0.3)).seconds
        @backoff = Math.min(@backoff * 2, 30) unless @reconnect
      end
    end

    def disconnect
      @stopped = true
      @sock.try &.close
    end

    private def id3(n : Int32) : Bytes
      Bytes[(n >> 16).to_u8!, (n >> 8).to_u8!, n.to_u8!]
    end

    private def keypair : {Bytes, Bytes}
      Crypto.keypair
    end

    private def child(node : WANode, tag : String) : WANode?
      c = node.content
      c.is_a?(Array(WANode)) ? c.find { |n| n.tag == tag } : nil
    end

    private def bytes_of(node : WANode, tag : String) : Bytes
      c = child(node, tag).try &.content
      case c
      when Bytes then c
      when String then c.to_slice
      else raise "missing #{tag}"
      end
    end

    private def user_of(jid : String) : String
      jid.split(/[:@]/)[0]
    end

    private def mine?(jid : String) : Bool
      u = user_of(jid)
      u == user_of(@jid) || (!@lid.empty? && u == user_of(@lid))
    end

  end
end

require "./client/send"
require "./client/send_api"
require "./client/forward"
require "./client/connection"
require "./client/pairing"
require "./client/iq"
require "./client/messages"
require "./client/quoted"
require "./client/cards"
require "./client/message_helpers"
require "./client/groups_plus"
require "./client/cache"
require "./client/calls"
require "./client/misc"
require "./client/messaging_plus"
require "./client/rich"
require "./client/native"
require "./client/profile"
require "./client/pollvotes"
require "./client/status"
require "./client/community_admin"
require "./client/retry"
require "./client/upload"
require "./client/groups"
require "./client/communities"
require "./client/actions"
require "./client/extras"
require "./types/events"
require "./client/dispatch"

require "./client/media_send"
require "./client/stickers"
require "./client/basics"
require "./utils/qr"
require "./manager"

require "./version"
require "./proto/extra"
require "./utils/throttle"
require "./router"
require "./client/features"

require "./client/more"
require "./client/toolkit"
require "./client/polls"
require "./client/buttons"
require "./client/lid"
require "./client/channels"
require "./client/history"
