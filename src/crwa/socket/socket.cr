require "http/web_socket"
require "uri"
require "random/secure"
require "../arm/arm"

module Crwa
  class Socket
    URL = "wss://web.whatsapp.com/ws/chat"
    ORIGIN = "https://web.whatsapp.com"
    USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

    # Connection header: 'W' 'A' magic=6 dictVersion=3
    CONN_HEADER = Bytes[0x57, 0x41, 0x06, 0x03]

    getter ws : HTTP::WebSocket
    @header_sent = false

    def initialize
      headers = HTTP::Headers{"Origin" => ORIGIN, "User-Agent" => USER_AGENT}
      @ws = HTTP::WebSocket.new(URI.parse(URL), headers: headers)
    end

    # Sends a frame: header (first time only) + 3-byte length + data
    def send_frame(data : Bytes)
      io = IO::Memory.new
      io.write(CONN_HEADER) unless @header_sent
      @header_sent = true
      len = data.size
      io.write_byte(((len >> 16) & 0xFF).to_u8)
      io.write_byte(((len >> 8) & 0xFF).to_u8)
      io.write_byte((len & 0xFF).to_u8)
      io.write(data)
      @ws.send(io.to_slice)
    end

    # ClientHello: HandshakeMessage { clientHello(1) { ephemeral(1) } }
    # In whatsmeow the clientHello field is field 2 of HandshakeMessage.
    def send_client_hello(ephemeral : Bytes)
      inner = Arm.bytes_field(1, ephemeral)      # ClientHello.ephemeral = 1
      outer = Arm.bytes_field(2, inner)          # HandshakeMessage.clientHello = 2
      send_frame(outer)
    end

    # A WebSocket message can carry several frames (or a partial one)
    def on_binary(&block : Bytes ->)
      pending = IO::Memory.new
      @ws.on_binary do |chunk|
        pending.write(chunk)
        data = pending.to_slice
        pos = 0
        while pos + 3 <= data.size
          len = (data[pos].to_i32 << 16) | (data[pos + 1].to_i32 << 8) | data[pos + 2].to_i32
          break if pos + 3 + len > data.size
          block.call(data[pos, len + 3].dup)
          pos += 3 + len
        end
        rest = data[pos, data.size - pos].dup
        pending = IO::Memory.new
        pending.write(rest)
      end
    end

    def on_close(&block : String?, String? ->)
      @ws.on_close { |code, reason| block.call(code.to_s, reason) }
    end

    def run
      @ws.run
    end

    def close
      @ws.close
    end
  end
end
