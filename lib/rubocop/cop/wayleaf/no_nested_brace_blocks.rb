module RuboCop
  module Cop
    module Wayleaf
      class NoNestedBraceBlocks < Base
        MSG = "Don't put a `{ }` block inside another `{ }` block. Name what the inner block builds in a small method, then compare the collections."

        def on_block(node)
          return unless brace_block?(node)

          node.body&.each_node(:block, :numblock, :itblock) do |inner|
            add_offense(inner.loc.begin) if brace_block?(inner)
          end
        end
        alias on_numblock on_block
        alias on_itblock on_block

        private

          def brace_block?(node)
            node.braces? && !node.lambda?
          end
      end
    end
  end
end
