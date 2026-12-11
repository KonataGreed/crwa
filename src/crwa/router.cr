module Crwa
  class Router
    alias Handler = Proc(Message, Array(String), Nil)
    alias Guard = Proc(Message, String, Bool)
    alias Fallback = Proc(Message, String, Array(String), Nil)

    getter prefix : String
    @guard : Guard?
    @fallback : Fallback?

    def initialize(@prefix : String = "!")
      @routes = {} of String => Handler
    end

    def command(name : String, *aliases : String, &block : Message, Array(String) ->)
      @routes[name.downcase] = block
      aliases.each { |a| @routes[a.downcase] = block }
    end

    def command(name : String, &block : Message, Array(String) ->)
      @routes[name.downcase] = block
    end

    def before(&block : Message, String -> Bool)
      @guard = block
    end

    def fallback(&block : Message, String, Array(String) ->)
      @fallback = block
    end

    def commands : Array(String)
      @routes.keys.sort
    end

    def command?(name : String) : Bool
      @routes.has_key?(name.downcase)
    end

    def remove(name : String) : Bool
      !@routes.delete(name.downcase).nil?
    end

    def help(title : String = "Commands") : String
      "#{CR.bold(title)}\n#{CR.bullets(commands.map { |name| "#{@prefix}#{name}" })}"
    end

    def handle(msg : Message) : Bool
      parsed = CR.parse_command(msg.text, @prefix) || return false
      name, args = parsed
      if guard = @guard
        return false unless guard.call(msg, name)
      end
      if handler = @routes[name]?
        handler.call(msg, args)
        true
      else
        @fallback.try &.call(msg, name, args)
        false
      end
    end
  end
end
