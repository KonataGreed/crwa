require "../proto/arm"
require "../proto/pb"
require "./media"

module Crwa
  record Location, latitude : Float64, longitude : Float64, name : String = "", address : String = ""
  record Contact, name : String, phone : String, vcard : String
  record Poll, name : String, options : Array(String), selectable : Int32
  record Extras, kind : Symbol, location : Location?, contacts : Array(Contact), poll : Poll?, view_once : Bool do
    def any? : Bool
      !location.nil? || !contacts.empty? || !poll.nil?
    end
  end

  module Content
    WRAPPERS = {37, 55, 134}

    def self.read(plain : Bytes, msg : Hash(Int32, Bytes)) : Extras
      place = (msg[5]? || msg[18]?).try { |raw| read_location(raw) }
      poll = (msg[49]? || msg[60]? || msg[64]?).try { |raw| read_poll(raw) }
      Extras.new(kind(msg), place, read_contacts(msg), poll, view_once?(plain))
    end

    def self.kind(msg : Hash(Int32, Bytes)) : Symbol
      LAYOUT.each { |name, layout| return name if msg.has_key?(layout.msg) }
      return :location if msg.has_key?(5)
      return :live_location if msg.has_key?(18)
      return :contact if msg.has_key?(4) || msg.has_key?(13)
      return :poll if {49, 60, 64}.any? { |field| msg.has_key?(field) }
      return :interactive if msg.has_key?(45)
      :text
    end

    def self.read_location(raw : Bytes) : Location?
      fields = Pb.parse(raw)
      lat = fields.find { |f| f.number == 1 && f.wire == 1 } || return nil
      lng = fields.find { |f| f.number == 2 && f.wire == 1 } || return nil
      name = fields.find { |f| f.number == 3 }.try(&.string) || ""
      address = fields.find { |f| f.number == 4 }.try(&.string) || ""
      Location.new(lat.uint.unsafe_as(Float64), lng.uint.unsafe_as(Float64), name, address)
    rescue
      nil
    end

    def self.read_contacts(msg : Hash(Int32, Bytes)) : Array(Contact)
      list = [] of Contact
      msg[4]?.try { |raw| read_contact(raw).try { |c| list << c } }
      msg[13]?.try do |raw|
        Pb.parse(raw).each do |f|
          next unless f.number == 2
          read_contact(f.bytes).try { |c| list << c }
        end
      end
      list
    rescue
      [] of Contact
    end

    def self.read_contact(raw : Bytes) : Contact?
      fields = Pb.parse(raw)
      vcard = fields.find { |f| f.number == 16 }.try(&.string) || ""
      name = fields.find { |f| f.number == 1 }.try(&.string) || ""
      return nil if vcard.empty? && name.empty?
      Contact.new(name, phone_of(vcard), vcard)
    end

    def self.phone_of(vcard : String) : String
      if m = vcard.match(/waid=(\d+)/)
        return m[1]
      end
      if m = vcard.match(/TEL[^:\n]*:([+\d\s\-()]+)/)
        return m[1].gsub(/\D/, "")
      end
      ""
    end

    def self.read_poll(raw : Bytes) : Poll?
      fields = Pb.parse(raw)
      name = fields.find { |f| f.number == 2 }.try(&.string) || return nil
      options = fields.select { |f| f.number == 3 }.compact_map do |f|
        f.message.find { |g| g.number == 1 }.try(&.string)
      end
      Poll.new(name, options, fields.find { |f| f.number == 4 }.try(&.int.to_i32) || 0)
    rescue
      nil
    end

    def self.view_once?(plain : Bytes) : Bool
      msg = Arm.decode(plain)
      if sent = msg[31]?
        inner = Arm.decode(sent)[2]? || return false
        return view_once?(inner)
      end
      WRAPPERS.any? { |field| msg.has_key?(field) }
    rescue
      false
    end
  end
end
