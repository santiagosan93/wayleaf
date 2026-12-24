module Packs
  class Pdf
    Result = Data.define(:data, :guide_pages, :replaced_characters)

    class UnreadablePicture < StandardError
      attr_reader :number

      def initialize(number)
        @number = number
        super("Picture #{number} couldn't be read")
      end
    end

    def self.render(content, paper_size)
      new(content, paper_size).render
    end

    def self.guide_pages(content, paper_size)
      new(content, paper_size).guide.page.count
    end

    def initialize(content, paper_size)
      @content = content
      @paper_size = paper_size
    end

    def guide
      @guide ||= Guide.fitted(@content, @paper_size)
    end

    def render
      page = guide.page
      guide_pages = page.count
      KidPages.new(page, @content).draw
      page.decorate(guide_pages: guide_pages, notice: @content.notice)

      Result.new(data: page.pdf.render, guide_pages: guide_pages, replaced_characters: page.replaced.to_a)
    end
  end
end
