require "../disk"
require "./ed25519"
require "../arm/arm"

module Crwa
  module Cert
    # true = reject servers whose leaf signature fails
    class_property strict : Bool = false
    def self.verify(chain : Bytes, static : Bytes, pin_path : String) : Nil
      fields = Arm.fields(chain)
      leaf = Arm.fields(fields[1]?.as?(Bytes) || raise "certificate has no leaf")
      middle = Arm.fields(fields[2]?.as?(Bytes) || raise "certificate has no intermediate")

      leaf_details = leaf[1].as(Bytes)
      leaf_info = Arm.fields(leaf_details)
      middle_info = Arm.fields(middle[1].as(Bytes))
      middle_key = middle_info[3].as(Bytes)

      (strict ? raise("invalid leaf signature") : Trace.warn("leaf signature not verified")) unless Ed25519.verify(middle_key, leaf_details, leaf[2].as(Bytes))
      raise "invalid intermediate issuer" unless Arm.uint(middle_info, 2) == 0
      raise "invalid leaf issuer" unless Arm.uint(leaf_info, 2) == Arm.uint(middle_info, 1)
      raise "certificate key does not match" unless leaf_info[3].as(Bytes) == static

      pinned = middle_key.hexstring
      if File.exists?(pin_path)
        raise "intermediate changed (delete #{pin_path} if legitimate)" unless File.read(pin_path).strip == pinned
      else
        Disk.write(pin_path, pinned)
      end
    end
  end
end
