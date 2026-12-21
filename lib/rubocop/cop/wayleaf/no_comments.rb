module RuboCop
  module Cop
    module Wayleaf
      class NoComments < Base
        MSG = "Remove this comment. If it truly has to stay, start it with `# exception:` and say why."
        EXCEPTION = /\A#\s*exception:\s*\S/i

        def on_new_investigation
          processed_source.comments.each do |comment|
            add_offense(comment) unless comment.text.match?(EXCEPTION)
          end
        end
      end
    end
  end
end
