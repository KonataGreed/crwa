module Crwa
  # Tiny command router. Call router.handle(msg) inside on_message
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

    # Registers a command and optional aliases
    def command(name : String, *aliases : String, &block : Message, Array(String) ->)
      @routes[name.downcase] = block
      aliases.each { |a| @routes[a.downcase] = block }
    end

    # Single-name overload (no aliases)
    def command(name : String, &block : Message, Array(String) ->)
      @routes[name.downcase] = block
    end

    # Runs before every matched command; return false to block it
    def before(&block : Message, String -> Bool)
      @guard = block
    end

    # Runs when a command is typed but not registered
    def fallback(&block : Message, String, Array(String) ->)
      @fallback = block
    end

    def commands : Array(String)
      @routes.keys.sort
    end

    def command?(name : String) : Bool
      @routes.has_key?(name.downcase)
    end

    # Unregisters a command or alias. True when it existed
    def remove(name : String) : Bool
      !@routes.delete(name.downcase).nil?
    end

    # Ready-made help text listing every command with the prefix
    def help(title : String = "Commands") : String
      "#{CR.bold(title)}\n#{CR.bullets(commands.map { |name| "#{@prefix}#{name}" })}"
    end

    # Returns true when a registered command ran. Arguments honor "quoted text"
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
