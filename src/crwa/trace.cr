module Crwa
  # Tiny logger. Set CRWA_LOG=debug|info|warn|error|off (default: info)
  module Trace
    LEVELS = {"debug" => 0, "info" => 1, "warn" => 2, "error" => 3, "off" => 9}
    class_property level : Int32 = LEVELS[ENV["CRWA_LOG"]?.try(&.downcase) || "info"]? || 1
    class_property sink : IO = STDOUT

    def self.debug? : Bool
      level <= 0
    end

    def self.debug(msg : String) : Nil
      write(0, "DEBUG", msg)
    end

    def self.info(msg : String) : Nil
      write(1, "INFO", msg)
    end

    def self.warn(msg : String) : Nil
      write(2, "WARN", msg)
    end

    def self.error(msg : String) : Nil
      write(3, "ERROR", msg)
    end

    private def self.write(lvl : Int32, tag : String, msg : String) : Nil
      return if lvl < level
      sink.puts "#{Time.local.to_s("%H:%M:%S")} #{tag.ljust(5)} #{msg}"
    end
  end
end
