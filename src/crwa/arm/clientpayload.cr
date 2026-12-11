require "./builder"

module Crwa
  module ClientPayload
    @@os_name = "crwa"
    @@platform_type = 1
    def self.os_name=(v : String); @@os_name = v; end
    def self.platform_type=(v : Int32); @@platform_type = v; end
    # AppVersion: current WhatsApp Web (2.3000.1058409283)
    def self.app_version : Bytes
      b = ArmBuilder.new
      b.varint_field(1, 2)
      b.varint_field(2, 3000)
      b.varint_field(3, 1058409283)
      b.to_slice
    end

    def self.user_agent : Bytes
      b = ArmBuilder.new
      b.varint_field(1, 14) # Platform.WEB (to be confirmed)
      b.message_field(2, app_version)
      b.string_field(3, "000")       # mcc
      b.string_field(4, "000")       # mnc
      b.string_field(5, "0.1")       # osVersion
      b.string_field(6, "")          # manufacturer
      b.string_field(7, "Desktop")   # device
      b.string_field(8, "0.1")       # osBuildNumber
      b.varint_field(10, 0)          # ReleaseChannel.RELEASE (to be confirmed)
      b.string_field(11, "en")       # localeLanguageIso6391
      b.string_field(12, "US")       # localeCountryIso31661Alpha2
      b.to_slice
    end

    def self.web_info : Bytes
      b = ArmBuilder.new
      b.varint_field(4, 0) # WebSubPlatform.WEB_BROWSER (to be confirmed)
      b.to_slice
    end

    # regid: 4 bytes big-endian, skey_id: 3 bytes (preKeyID[1:] in Go), identity_pub: 32 bytes,
    # skey_pub: 32 bytes, skey_sig: 64 bytes, device_props: bytes of a DeviceProps protobuf
    def self.device_pairing_data(regid4 : Bytes, identity_pub32 : Bytes, skey_id3 : Bytes,
                                  skey_pub32 : Bytes, skey_sig64 : Bytes, build_hash16 : Bytes,
                                  device_props : Bytes) : Bytes
      b = ArmBuilder.new
      b.bytes_field(1, regid4)
      b.bytes_field(2, Bytes[5_u8]) # eKeytype: ecc.DjbType == 5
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
      b.string_field(1, @@os_name) # os
      # Version (field 2 of DeviceProps, AppVersion submessage with 1=primary,2=secondary,3=tertiary)
      ver = ArmBuilder.new
      ver.varint_field(1, 0)
      ver.varint_field(2, 1)
      ver.varint_field(3, 0)
      b.message_field(2, ver.to_slice)
      b.varint_field(3, @@platform_type)
      b.to_slice
    end

    # waVersion "2.3000.1058409283" -> MD5 hash of the string
    def self.wa_version_hash : Bytes
      Crypto.md5("2.3000.1058409283".to_slice)
    end

    def self.registration_payload(regid4 : Bytes, identity_pub32 : Bytes, skey_id3 : Bytes,
                                   skey_pub32 : Bytes, skey_sig64 : Bytes) : Bytes
      b = ArmBuilder.new
      b.bool_field(3, false) # passive
      b.message_field(5, user_agent)
      b.message_field(6, web_info)
      b.varint_field(12, 1) # ConnectType.WIFI_UNKNOWN (to be confirmed)
      b.varint_field(13, 1) # ConnectReason.USER_ACTIVATED (to be confirmed)
      pairing = device_pairing_data(regid4, identity_pub32, skey_id3, skey_pub32, skey_sig64,
        wa_version_hash, device_props)
      b.message_field(19, pairing)
      b.bool_field(33, false) # pull
      b.to_slice
    end
  end
end
