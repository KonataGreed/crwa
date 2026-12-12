module Crwa
  class Client
    private def handshake(data : Bytes)
      msg = Arm.decode(data)
      hello = Arm.decode(msg[3]? || raise "missing serverHello")
      eph_s = hello[1]? || raise "missing ephemeral"
      @nh.authenticate(eph_s)
      @nh.mix_shared_secret(@eph_priv, eph_s)
      static = @nh.decrypt(hello[2]? || raise "missing static")
      @nh.mix_shared_secret(@eph_priv, static)
      Cert.verify(@nh.decrypt(hello[3]? || raise "missing payload"), static, "#{@session}.certpin")

      encrypted_pub = @nh.encrypt(@noise_pub)
      @nh.mix_shared_secret(@noise_priv, eph_s)

      payload = if @jid.empty?
        sig = XEdDSA.sign(@identity_priv, Bytes[5_u8] + @skey_pub)
        ClientPayload.registration_payload(@regid, @identity_pub, id3(1), @skey_pub, sig)
      else
        login_payload
      end

      inner = ArmBuilder.new
      inner.bytes_field(1, encrypted_pub)
      inner.bytes_field(2, @nh.encrypt(payload))
      finish = ArmBuilder.new
      finish.message_field(4, inner.to_slice)
      @sock.not_nil!.send_frame(finish.to_slice)

      write_key, read_key = @nh.finish_keys
      @ns = NoiseSocket.new(write_key, read_key)
    end

    private def handle_data(data : Bytes)
      plain = @ns.not_nil!.decrypt(data)
      body = plain[1, plain.size - 1]
      if plain[0] & 2 != 0
        body = Compress::Zlib::Reader.open(IO::Memory.new(body)) { |z| z.getb_to_end }
      end
      node = Crwa.decode_node(body)
      Trace.debug("<- #{node.dump}") if Trace.debug?
      if node.tag == "iq" && (id = node.attrs["id"]?) && (channel = @pending.delete(id))
        channel.send(node)
        return
      end
      if node.tag == "ack" && (error = node.attrs["error"]?)
        Trace.warn "server rejected the send: #{error} #{node.attrs}"
      end

      case node.tag
      when "iq" then handle_iq(node)
      when "success"
        @lid = node.attrs["lid"]? || ""
        on_success
      when "message" then handle_message(node)
      when "stream:error"
        reasons = node.content.as?(Array(WANode)).try(&.map { |n| "#{n.tag} #{n.attrs}" })
        Trace.warn "stream:error #{node.attrs} #{reasons}"
        if node.attrs["code"]? == "401"
          File.delete?(@session)
          @logged_out = true
          @on_logged_out.try &.call
        elsif child(node, "conflict")
          @stopped = true
        end
      when "notification" then handle_notification(node)
      when "receipt" then handle_receipt(node)
      when "presence" then emit_presence(node)
      when "chatstate" then emit_chat_state(node)
      when "call"
        handle_call(node)
        @on_node.try &.call(node)
      when "ib"
        if child(node, "offline_preview")
          send_node(WANode.new("ib", content: [WANode.new("offline_batch", {"count" => "100"})]))
        end
      else @on_node.try &.call(node)
      end
    end

    @send_lock = Mutex.new

    private def send_node(node : WANode)
      @send_lock.synchronize do
        Trace.debug("-> #{node.dump}") if Trace.debug?
        @sock.not_nil!.send_frame(@ns.not_nil!.encrypt(Crwa.encode_node(node)))
      end
    end

    private def login_payload : Bytes
      user, device = @jid.split('@')[0].split(':')
      b = ArmBuilder.new
      b.varint_field(1, user.to_u64)
      b.bool_field(3, true)
      b.message_field(5, ClientPayload.user_agent)
      b.message_field(6, ClientPayload.web_info)
      b.varint_field(12, 1)
      b.varint_field(13, 1)
      b.varint_field(18, device.to_u32)
      b.bool_field(33, true)
      b.to_slice
    end

    private def on_success
      @backoff = 1
      upload_prekeys if !@uploaded || store.prekey_count < 10
      attrs = {"to" => SERVER, "type" => "set", "xmlns" => "passive", "id" => Random::Secure.hex(8)}
      send_node(WANode.new("iq", attrs, [WANode.new("active")]))
      dispatch("on_connected") { @on_connected.try &.call }
      current = @sock
      spawn do
        while @sock == current
          sleep 25.seconds
          break unless @sock == current
          begin
            send_node(WANode.new("iq", {"to" => SERVER, "type" => "get", "xmlns" => "w:p", "id" => Random::Secure.hex(8)}))
          rescue
            break
          end
        end
      end
    end
  end
end
