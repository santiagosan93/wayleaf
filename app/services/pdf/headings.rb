module Pdf
  module Headings
    MAX_SUBTITLE_LENGTH = 60
    WRAPPED_LINES = 2
    LISTED = 3
    SPREAD = 0.2

    def self.starts(body)
      lines = ContentsPage.lines_outside(body)
      worded = select(lines, body) { |line| Heading.any?(line.text, large: line.large) }
      chapters, others = worded.partition { |index| Heading::CHAPTER.match?(body.lines[index].text) }

      page_count(chapters, body) >= 2 ? starts_at(worded, body) : numbered(lines, others, body)
    end

    def self.numbered(lines, others, body)
      found = select(lines, body) { |line| Heading.number_line?(line.text, large: line.large) }
      chapters = found.drop_while { |index| Numbering.value(body.lines[index].text) != 1 }
      starts = starts_at((others + chapters).sort, body)
      in_order = Numbering.in_order(starts)

      return [] if in_order.size < 2 || in_order.size != chapters.size || page_count(chapters, body) != chapters.size

      in_order.last.line - in_order.first.line >= body.lines.size * SPREAD ? starts : []
    end

    def self.select(lines, body)
      unlisted(lines.select { |index| yield body.lines[index] }, body)
    end

    def self.page_count(indexes, body)
      indexes.map { |index| body.lines[index].page }.uniq.size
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

    private_class_method :numbered, :select, :page_count, :starts_at, :unlisted, :title, :subtitle?
  end
end
