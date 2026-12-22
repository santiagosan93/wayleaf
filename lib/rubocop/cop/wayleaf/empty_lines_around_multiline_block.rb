module RuboCop
  module Cop
    module Wayleaf
      class EmptyLinesAroundMultilineBlock < Base
        extend AutoCorrector

        MSG_BEFORE = "Add an empty line before a multi-line `do ... end` block."
        MSG_AFTER = "Add an empty line after a multi-line `do ... end` block."

        def on_begin(node)
          return if node.loc.begin

          statements = node.children

          statements.each_with_index do |statement, index|
            next unless multiline_do_block?(statement)

            check_before(statement, statements[index - 1]) unless index.zero?
            check_after(statement) unless index == statements.size - 1
          end
        end

        private

        def multiline_do_block?(statement)
          return false unless statement.multiline?

          statement.each_node(:block, :numblock).any? do |block|
            block.loc.end &&
              block.loc.end.is?("end") &&
              block.loc.end.end_pos == statement.source_range.end_pos
          end
        end

        def check_before(statement, previous)
          return if multiline_do_block?(previous)

          line = first_line_with_comments(statement)
          return if blank?(line - 1)

          range = processed_source.buffer.line_range(line)

          add_offense(trimmed(range), message: MSG_BEFORE) do |corrector|
            corrector.insert_before(range, "\n")
          end
        end

        def check_after(statement)
          line = statement.last_line
          return if blank?(line + 1)

          range = processed_source.buffer.line_range(line)

          add_offense(trimmed(range), message: MSG_AFTER) do |corrector|
            corrector.insert_after(range, "\n")
          end
        end

        def trimmed(range)
          indent = range.source[/\A\s*/].size

          range.with(begin_pos: range.begin_pos + indent)
        end

        def first_line_with_comments(statement)
          line = statement.first_line

          line -= 1 while line > 1 && processed_source.lines[line - 2].strip.start_with?("#")

          line
        end

        def blank?(line)
          processed_source.lines[line - 1].to_s.strip.empty?
        end
      end
    end
  end
end
