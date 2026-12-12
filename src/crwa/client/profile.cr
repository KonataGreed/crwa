module Crwa
  class Client
    PRIVACY_NAMES = %w(last online profile status groupadd readreceipts calladd messages)

    def privacy_settings : Hash(String, String)
      response = request("privacy", [WANode.new("privacy")], "get")
      settings = {} of String => String
      children(child(response, "privacy")).each do |node|
        next unless node.tag == "category"
        name = node.attrs["name"]? || next
        settings[name] = node.attrs["value"]? || ""
      end
      settings
    end

    def set_privacy(name : String, value : String)
      raise ArgumentError.new("unknown privacy setting #{name.inspect}, use #{PRIVACY_NAMES.join(", ")}") unless PRIVACY_NAMES.includes?(name)
      raise ArgumentError.new("privacy value is empty") if value.empty?
      category = WANode.new("category", {"name" => name, "value" => value})
      request("privacy", [WANode.new("privacy", content: [category])], "set")
    end

    def set_default_ephemeral(seconds : Int32)
      raise ArgumentError.new("seconds cannot be negative") if seconds < 0
      request("disappearing_mode", [WANode.new("disappearing_mode", {"duration" => seconds.to_s})], "set")
    end
  end
end
