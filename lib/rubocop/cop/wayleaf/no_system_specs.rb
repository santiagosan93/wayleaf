module RuboCop
  module Cop
    module Wayleaf
      class NoSystemSpecs < Base
        MSG = "System specs are banned: check the browser locally with the verify-wayleaf skill, and cover server behaviour with a request spec."
        SYSTEM_SPEC_PATH = %r{(\A|/)spec/system/}

        def_node_matcher :system_type?, "(pair (sym :type) (sym :system))"

        def on_new_investigation
          return unless processed_source.file_path.to_s.match?(SYSTEM_SPEC_PATH)

          add_global_offense(MSG)
        end

        def on_pair(node)
          add_offense(node) if system_type?(node)
        end
      end
    end
  end
end
