module RuboCop
  module Cop
    module Wayleaf
      class NoFindInControllers < Base
        MSG = "`%<method>s` answers a bare 404 when the record is gone. Use `find_by` and redirect with a notice through a gone helper such as `book_gone` or `group_gone`."
        RAISING_LOOKUPS = %i[ find find_by! find_sole_by sole take! first! last! ].freeze
        RESTRICT_ON_SEND = RAISING_LOOKUPS
        EXCEPTION = /\A#\s*exception:\s*\S/i

        def on_send(node)
          return if node.method?(:find) && (node.arguments.empty? || node.block_argument? || node.block_literal?)
          return if exception_above?(node)

          add_offense(node.loc.selector, message: format(MSG, method: node.method_name))
        end
        alias on_csend on_send

        private

          def exception_above?(node)
            processed_source.comments.any? { |comment| comment.loc.line == node.first_line - 1 && comment.text.match?(EXCEPTION) }
          end
      end
    end
  end
end
