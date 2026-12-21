module RuboCop
  module Cop
    module Wayleaf
      class EnvBoolean < Base
        MSG = 'Use "true" or "false" for on/off environment variables, not "1" or "0".'
        RESTRICT_ON_SEND = %i[fetch == != ===].freeze
        NUMERIC_SWITCHES = %w[0 1].freeze

        def_node_matcher :env_read?, "(send (const {nil? cbase} :ENV) {:fetch :[]} ...)"

        def on_send(node)
          switch = node.method?(:fetch) ? fetch_default(node) : compared_value(node)
          add_offense(switch) if switch
        end

        def on_block(node)
          call = node.send_node
          body = node.body
          add_offense(body) if env_read?(call) && call.method?(:fetch) && call.arguments.one? && numeric_switch?(body)
        end

        def on_or(node)
          add_offense(node.rhs) if env_read?(node.lhs) && numeric_switch?(node.rhs)
        end

        private

        def fetch_default(node)
          default = node.arguments[1]
          default if env_read?(node) && numeric_switch?(default)
        end

        def compared_value(node)
          left = node.receiver
          right = node.first_argument
          return unless left && right
          return right if env_read?(left) && numeric_switch?(right)

          left if env_read?(right) && numeric_switch?(left)
        end

        def numeric_switch?(node)
          node&.str_type? && NUMERIC_SWITCHES.include?(node.value)
        end
      end
    end
  end
end
