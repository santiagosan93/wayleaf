module RuboCop
  module Cop
    module Wayleaf
      class AvoidTap < Base
        MSG = "Assign the object to a local variable and work on it instead of using `tap`."
        RESTRICT_ON_SEND = %i[tap].freeze

        def on_send(node)
          add_offense(node.loc.selector)
        end
        alias on_csend on_send
      end
    end
  end
end
