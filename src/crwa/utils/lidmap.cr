require "json"

module Crwa
  class LidMap
    getter pairs : Hash(String, String)

    def initialize(@pairs : Hash(String, String) = {} of String => String)
    end

    def self.load(path : String) : LidMap
      return new unless File.exists?(path)
      new(Hash(String, String).from_json(File.read(path)))
    rescue
      new
    end

    def [](jid : String) : String?
      @pairs[jid]?
    end

    def []?(jid : String) : String?
      @pairs[jid]?
    end

    def learn(lid : String, phone : String) : Bool
      return false if @pairs[lid]? == phone && @pairs[phone]? == lid
      @pairs[lid] = phone
      @pairs[phone] = lid
      true
    end

    def lids : Hash(String, String)
      @pairs.select { |key, _| key.ends_with?("@lid") }
    end
  end
end
