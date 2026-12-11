module Crwa
  # Runs several accounts (main bot + sub-bots), one session file each
  class Manager
    getter bots = {} of String => Client

    def initialize(@dir : String = "sessions")
      Dir.mkdir_p(@dir)
    end

    def path(name : String) : String
      "#{@dir}/#{name.gsub(/[^\w-]/, "_")}.json"
    end

    # Creates a client. Set its callbacks, then call start
    def add(name : String, phone : String? = nil, browser : Browser = Browsers::CHROME) : Client
      raise "bot #{name} already exists" if @bots.has_key?(name)
      c = Client.new(path(name))
      c.browser = browser
      phone.try { |p| c.pair_phone(p) }
      @bots[name] = c
    end

    # Connects in its own fiber
    def start(name : String)
      c = @bots[name]
      spawn { c.connect }
    end

    # Loads and starts every saved session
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

    # Stops the bot and deletes its session files
    def remove(name : String)
      stop(name)
      Dir.glob("#{path(name)}*").each { |f| File.delete(f) }
    end

    # Keeps the main fiber alive
    def run
      sleep
    end
  end
end
