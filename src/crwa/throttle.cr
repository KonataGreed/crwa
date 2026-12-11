module Crwa
  class Throttle
    def initialize(@gap : Time::Span = 1.second)
      @last = Time.instant - @gap
      @lock = Mutex.new
    end

    def wait : Nil
      @lock.synchronize do
        left = @gap - (Time.instant - @last)
        sleep left if left > Time::Span.zero
        @last = Time.instant
      end
    end
  end

  class Cooldown
    def initialize(@span : Time::Span = 5.seconds)
      @last = {} of String => Time::Instant
      @lock = Mutex.new
    end

    def ready?(key : String) : Bool
      @lock.synchronize do
        now = Time.instant
        previous = @last[key]?
        if previous && now - previous < @span
          false
        else
          @last[key] = now
          true
        end
      end
    end

    def left(key : String) : Time::Span
      @lock.synchronize do
        previous = @last[key]?
        return Time::Span.zero unless previous
        remaining = @span - (Time.instant - previous)
        remaining > Time::Span.zero ? remaining : Time::Span.zero
      end
    end

    def purge : Int32
      @lock.synchronize do
        now = Time.instant
        stale = @last.select { |_, at| now - at >= @span }.keys
        stale.each { |key| @last.delete(key) }
        stale.size
      end
    end

    def size : Int32
      @lock.synchronize { @last.size }
    end

    def reset(key : String) : Nil
      @lock.synchronize { @last.delete(key) }
      nil
    end
  end
end
