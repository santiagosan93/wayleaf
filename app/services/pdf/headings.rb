module Pdf
  module Headings
    MAX_SUBTITLE_LENGTH = 60
    WRAPPED_LINES = 2
    LISTED = 3

    def self.starts(_document, body)
      contents = ContentsPage.pages(body).to_set
      headings = body.lines.each_index.select { |index| heading?(body.lines[index], contents) }

      unlisted(headings, body).map { |index| Start.new(title: title(body, index), line: index, depth: 0, part: nil) }
    end

    def self.heading?(line, contents)
      !contents.include?(line.page) && (Heading.line?(line.text) || Heading.part?(line.text))
    end

    def self.unlisted(headings, body)
      runs = headings.chunk_while { |above, below| below == above + 1 && body.lines[above].page == body.lines[below].page }
      runs.reject { |run| run.size >= LISTED }.flatten
    end

    def self.title(body, index)
      heading, *following = body.lines[index, WRAPPED_LINES + 1]
      wrapped = following.take_while { |line| body.heading_continues?(heading, line) }
      return [ heading, *wrapped ].map(&:text).join(" ") unless Heading.bare?(heading.text)

      wrapped = following.take(1).select { |line| subtitle?(line, heading, following[1]) } if wrapped.empty?
      return heading.text if wrapped.empty?

      "#{heading.text.delete_suffix(".")}. #{wrapped.map(&:text).join(" ")}"
    end

    def self.subtitle?(subtitle, heading, after)
      text = subtitle.text

      subtitle.page == heading.page && text.length <= MAX_SUBTITLE_LENGTH && !Heading.line?(text) &&
        text.match?(/\A[[:upper:]“"'‘]/) && !text.match?(/[.,;:!?”"’]\z/) && (after.nil? || after.opens_paragraph)
    end

    private_class_method :heading?, :unlisted, :title, :subtitle?
  end
end
