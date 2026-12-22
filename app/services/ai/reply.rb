module Ai
  Reply = Data.define(:content, :usage, :content_type) do
    def initialize(content:, usage:, content_type: nil)
      super
    end

    def refused?
      content.nil?
    end
  end
end
