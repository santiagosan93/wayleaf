module Ai
  Reply = Data.define(:content, :usage) do
    def refused?
      content.nil?
    end
  end
end
