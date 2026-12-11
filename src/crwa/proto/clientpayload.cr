require "./builder"

module Crwa
  module ClientPayload
    @@os_name = "crwa"
    @@platform_type = 1
    @@os_version = "0.1"
    @@history = false
    def self.os_name=(v : String); @@os_name = v; end
    def self.platform_type=(v : Int32); @@platform_type = v; end
    def self.os_version=(v : String); @@os_version = v; end
    def self.history=(v : Bool); @@history = v; end
    def self.app_version : Bytes
      b = ArmBuilder.new
      b.varint_field(1, 2)
      b.varint_field(2, 3000)
      b.varint_field(3, 1058409283)
      b.to_slice
    end

    def self.user_agent : Bytes
      b = ArmBuilder.new
      b.varint_field(1, 14)
      b.message_field(2, app_version)
      b.string_field(3, "000")
      b.string_field(4, "000")
      b.string_field(5, @@os_version)
      b.string_field(6, "")
      b.string_field(7, "Desktop")
      b.string_field(8, "0.1")
      b.varint_field(10, 0)
      b.string_field(11, "en")
      b.string_field(12, "US")
      b.to_slice
    end

    def self.web_info : Bytes
      b = ArmBuilder.new
      b.varint_field(4, 0)
      b.to_slice
    end

    def self.device_pairing_data(regid4 : Bytes, identity_pub32 : Bytes, skey_id3 : Bytes,
                                  skey_pub32 : Bytes, skey_sig64 : Bytes, build_hash16 : Bytes,
                                  device_props : Bytes) : Bytes
      b = ArmBuilder.new
      b.bytes_field(1, regid4)
      b.bytes_field(2, Bytes[5_u8])
      b.bytes_field(3, identity_pub32)
      b.bytes_field(4, skey_id3)
      b.bytes_field(5, skey_pub32)
      b.bytes_field(6, skey_sig64)
      b.bytes_field(7, build_hash16)
      b.bytes_field(8, device_props)
      b.to_slice
    end

    def self.device_props : Bytes
      b = ArmBuilder.new
      b.string_field(1, @@os_name)
      ver = ArmBuilder.new
      ver.varint_field(1, 0)
      ver.varint_field(2, 1)
      ver.varint_field(3, 0)
      b.message_field(2, ver.to_slice)
      b.varint_field(3, @@platform_type)
      if @@history
        b.bool_field(4, true)
        cfg = ArmBuilder.new
        cfg.varint_field(1, 365)
        cfg.varint_field(2, 10240)
        cfg.varint_field(3, 10240)
        b.message_field(5, cfg.to_slice)
      end
      b.to_slice
    end

    def self.wa_version_hash : Bytes
      Crypto.md5("2.3000.1058409283".to_slice)
    end

    def self.registration_payload(regid4 : Bytes, identity_pub32 : Bytes, skey_id3 : Bytes,
                                   skey_pub32 : Bytes, skey_sig64 : Bytes) : Bytes
      b = ArmBuilder.new
      b.bool_field(3, false)
      b.message_field(5, user_agent)
      b.message_field(6, web_info)
      b.varint_field(12, 1)
      b.varint_field(13, 1)
      pairing = device_pairing_data(regid4, identity_pub32, skey_id3, skey_pub32, skey_sig64,
        wa_version_hash, device_props)
      b.message_field(19, pairing)
      b.bool_field(33, false)
      b.to_slice
    end
  end
end
