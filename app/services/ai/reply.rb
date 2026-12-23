module Ai
  Reply = Data.define(:content, :usage, :content_type) do
    def initialize(content:, usage:, content_type: nil)
      super
    end

    def refused?
      content.nil?
    end

    def attach_to(attachment, basename)
      type = content_type || "image/png"
      extension = MiniMime.lookup_by_content_type(type)&.extension || "png"
      attachment.attach(io: StringIO.new(content), filename: "#{basename}.#{extension}", content_type: type)
    end
  end
end
