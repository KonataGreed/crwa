module Crwa
  class Client
    private def dispatch(&block : ->)
      spawn do
        block.call
      rescue ex
        @on_error.try &.call(ex)
      end
    end
  end
end
