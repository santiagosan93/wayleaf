module Pdf
  module Headings
    MAX_SUBTITLE_LENGTH = 60
    WRAPPED_LINES = 2
    LISTED = 3
    SPREAD = 0.2

    def self.starts(_document, body)
      contents = ContentsPage.pages(body).to_set
      story = body.lines.each_index.reject { |index| contents.include?(body.lines[index].page) }
      worded = unlisted(story.select { |index| Heading.any?(body.lines[index].text, large: body.lines[index].large) }, body)
      chapters, others = worded.partition { |index| Heading::CHAPTER.match?(body.lines[index].text) }

      pages(chapters, body).size >= 2 ? starts_at(worded, body) : numbered(story, others, body)
    end

    def self.numbered(story, others, body)
      found = unlisted(story.select { |index| body.lines[index].large && Heading.number_line?(body.lines[index].text) }, body)
      chapters = found.drop_while { |index| Numbering.value(body.lines[index].text) != 1 }
      starts = starts_at((others + chapters).sort, body)
      in_order = Numbering.in_order(starts)

      believable = in_order.size >= 2 && in_order.size == chapters.size && pages(chapters, body).size == chapters.size
      believable && in_order.last.line - in_order.first.line >= body.lines.size * SPREAD ? starts : []
    end

    def self.pages(indexes, body)
      indexes.map { |index| body.lines[index].page }.uniq
    end

    def self.starts_at(indexes, body)
      headings = indexes.to_set
      indexes.map { |index| Start.new(title: title(body, index, headings), line: index, depth: 0, part: nil) }
    end

    def self.unlisted(headings, body)
      runs = headings.chunk_while { |above, below| below == above + 1 && body.lines[above].page == body.lines[below].page }
      runs.reject { |run| run.size >= LISTED }.flatten
    end

    def self.title(body, index, headings)
      own_lines = (index + 1..index + WRAPPED_LINES).take_while { |line| headings.exclude?(line) }.size
      heading, *following = body.lines[index, own_lines + 1]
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

    private_class_method :numbered, :pages, :starts_at, :unlisted, :title, :subtitle?
  end
end
