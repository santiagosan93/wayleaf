module RuboCop
  module Cop
    module Wayleaf
      class EnvFetch < Base
        MSG = 'Read environment variables with `ENV.fetch("NAME", default)`, not `ENV["NAME"]`.'
        RESTRICT_ON_SEND = %i[[]].freeze
        WRITES = %i[or_asgn and_asgn op_asgn].freeze

        def_node_matcher :env_read?, "(send (const {nil? cbase} :ENV) :[] _)"

        def on_send(node)
          return unless env_read?(node)
          return if WRITES.include?(node.parent&.type) && node.parent.children.first.equal?(node)

          add_offense(node)
        end
      end
    end
  end
end
