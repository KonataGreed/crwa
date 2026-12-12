module Crwa
  class Client
    property cache_limit : Int32 = 500

    @cache = {} of String => Message

    def cached_message(chat : String, id : String) : Message?
      @cache["#{chat}|#{id}"]?
    end

    def cache_size : Int32
      @cache.size
    end

    def clear_cache : Nil
      @cache.clear
    end

    private def remember_message(message : Message) : Nil
      return if @cache_limit <= 0
      @cache["#{message.chat}|#{message.id}"] = message
      while @cache.size > @cache_limit
        @cache.shift
      end
    end
  end
end
