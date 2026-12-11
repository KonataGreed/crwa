module Crwa
  class Client
    private def request_code
      @code = String.build do |s|
        bits = Random::Secure.random_bytes(5).reduce(0_u64) { |a, b| (a << 8) | b }
        8.times { |i| s << ALPHABET[((bits >> (35 - i * 5)) & 31).to_i] }
      end
      salt = Random::Secure.random_bytes(32)
      iv = Random::Secure.random_bytes(16)
      wrapped = salt + iv + aes_ctr(code_key(salt), iv, @link_pub)
      @code_iq = Random::Secure.hex(8)
      link_iq(@code_iq, "companion_hello", [
        WANode.new("link_code_pairing_wrapped_companion_ephemeral_pub", content: wrapped),
        WANode.new("companion_server_auth_key_pub", content: @noise_pub),
        WANode.new("companion_platform_id", content: @browser_id.to_s.to_slice),
        WANode.new("companion_platform_display", content: @browser_name.to_slice),
        WANode.new("link_code_pairing_nonce", content: Bytes[0_u8]),
      ], {"should_show_push_notification" => "true"})
    end

    private def code_key(salt : Bytes) : Bytes
      OpenSSL::PKCS5.pbkdf2_hmac(@code, salt, 131072,
        algorithm: OpenSSL::Algorithm::SHA256, key_size: 32)
    end

    private def aes_ctr(key : Bytes, iv : Bytes, data : Bytes) : Bytes
      cipher = OpenSSL::Cipher.new("aes-256-ctr")
      cipher.encrypt
      cipher.key = key
      cipher.iv = iv
      out = IO::Memory.new
      out.write(cipher.update(data))
      out.write(cipher.final)
      out.to_slice
    end

    private def link_iq(id : String, stage : String, children : Array(WANode), extra = {} of String => String)
      attrs = {"jid" => "#{@phone}#{SERVER}", "stage" => stage}.merge(extra)
      reg = WANode.new("link_code_companion_reg", attrs, children)
      send_node(WANode.new("iq", {"to" => SERVER, "type" => "set", "xmlns" => "md", "id" => id}, [reg]))
    end

    private def finish_code(reg : WANode)
      wrapped = bytes_of(reg, "link_code_pairing_wrapped_primary_ephemeral_pub")
      primary_identity = bytes_of(reg, "primary_identity_pub")
      primary_eph = aes_ctr(code_key(wrapped[0, 32]), wrapped[32, 16], wrapped[48, 32])

      shared = Crypto.x25519_shared(@link_priv, primary_eph)
      random = Random::Secure.random_bytes(32)
      salt = Random::Secure.random_bytes(32)
      nonce = Random::Secure.random_bytes(12)
      key = Crypto.hkdf(shared, salt, "link_code_pairing_key_bundle_encryption_key".to_slice, 32)
      bundle = Gcm.encrypt(key, nonce, Bytes.empty, @identity_pub + primary_identity + random)

      identity_shared = Crypto.x25519_shared(@identity_priv, primary_identity)
      @adv_secret = Crypto.hkdf(shared + identity_shared + random, Bytes.empty, "adv_secret".to_slice, 32)

      link_iq(Random::Secure.hex(8), "companion_finish", [
        WANode.new("link_code_pairing_wrapped_key_bundle", content: salt + nonce + bundle),
        WANode.new("companion_identity_public", content: @identity_pub),
        WANode.new("link_code_pairing_ref", content: @ref),
      ])
      Trace.info "Code accepted, waiting for pair-success..."
    end

    # Protobuf: ADVSignedDeviceIdentityHMAC { 1=details, 2=hmac }
    # ADVSignedDeviceIdentity { 1=details, 2=accountSignatureKey, 3=accountSignature, 4=deviceSignature }
    private def handle_pair_success(node : WANode, ps : WANode)
      hmac_bytes = bytes_of(ps, "device-identity")
      hmac_fields = Arm.decode(hmac_bytes)
      details = hmac_fields[1]
      given_hmac = hmac_fields[2]

      calc_hmac = Crypto.hmac_sha256(@adv_secret, details)
      raise "pairing HMAC mismatch" unless calc_hmac == given_hmac

      signed = Arm.decode(details)
      inner_details = signed[1]
      account_sig_key = signed[2]
      account_sig = signed[3]

      account_msg = Bytes[6_u8, 0_u8] + inner_details + @identity_pub
      raise "invalid account signature" unless XEdDSA.verify(account_sig_key, account_msg, account_sig)

      device_msg = Bytes[6_u8, 1_u8] + inner_details + @identity_pub + account_sig_key
      device_sig = XEdDSA.sign(@identity_priv, device_msg)

      signed_out = ArmBuilder.new
      signed_out.bytes_field(1, inner_details)
      signed_out.bytes_field(3, account_sig)
      signed_out.bytes_field(4, device_sig)

      account = ArmBuilder.new
      account.bytes_field(1, inner_details)
      account.bytes_field(2, account_sig_key)
      account.bytes_field(3, account_sig)
      account.bytes_field(4, device_sig)
      Disk.write("#{@session}.account", Base64.strict_encode(account.to_slice))

      device_node = child(ps, "device")
      jid = device_node.try(&.attrs["jid"]?) || ""
      biz = child(ps, "biz").try(&.attrs["name"]?) || ""
      platform = child(ps, "platform").try(&.attrs["name"]?) || ""
      Trace.info "pair-success: jid=#{jid} biz=#{biz} platform=#{platform}"

      sign_node = WANode.new("pair-device-sign", content: [
        WANode.new("device-identity", {"key-index" => key_index(inner_details).to_s}, signed_out.to_slice),
      ])
      send_node(WANode.new("iq", {"to" => SERVER, "type" => "result", "id" => node.attrs["id"]}, [sign_node]))
      @jid = jid
      save
      @reconnect = true
      Trace.info "Linked! Session saved."
    end

    # ADVDeviceIdentity: field 3 = keyIndex (all earlier fields are varints)
    private def key_index(data : Bytes) : UInt64
      pos = 0
      read = -> do
        v = 0_u64
        shift = 0
        loop do
          b = data[pos]
          pos += 1
          v |= (b & 0x7F).to_u64 << shift
          break if b < 0x80
          shift += 7
        end
        v
      end
      while pos < data.size
        tag = read.call
        break unless tag & 7 == 0
        value = read.call
        return value if tag >> 3 == 3
      end
      0_u64
    end
  end
end
