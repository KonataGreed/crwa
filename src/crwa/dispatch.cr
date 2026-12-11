module Crwa
  class Client
    private def dispatch(name : String, &block : ->)
      spawn do
        block.call
      rescue ex
        Trace.error "error in #{name}: #{ex.message}"
        @on_error.try &.call(ex)
      end
    end
  end
end
