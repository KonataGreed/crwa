module Crwa
  class Manager
    getter bots = {} of String => Client

    def initialize(@dir : String = "crwa/sessions")
      Dir.mkdir_p(@dir)
    end

    def path(name : String) : String
      "#{@dir}/#{name.gsub(/[^\w-]/, "_")}.json"
    end

    def add(name : String, phone : String? = nil, browser : Browser = Browsers::CHROME) : Client
      raise "bot #{name} already exists" if @bots.has_key?(name)
      c = Client.new(path(name))
      c.browser = browser
      phone.try { |p| c.pair_phone(p) }
      @bots[name] = c
    end

    def start(name : String)
      c = @bots[name]
      spawn { c.connect }
    end

    def restore(&block : String, Client ->)
      Dir.glob("#{@dir}/*.json").each do |file|
        name = File.basename(file, ".json")
        next if @bots.has_key?(name)
        c = add(name)
        block.call(name, c)
        start(name)
      end
    end

    def stop(name : String)
      @bots.delete(name).try &.disconnect
    end

    def remove(name : String)
      stop(name)
      Dir.glob("#{path(name)}*").each { |f| File.delete(f) }
    end

    def run
      sleep
    end
  end
end
