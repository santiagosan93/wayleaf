module Pdf
  class Body
    Line = Data.define(:text, :page, :x, :y, :right, :size, :large, :opens_paragraph)

    HEADING_LINES = 3
    MAX_HEADING_LENGTH = 200
    SENTENCE_END = /[.!?…:—"”]["'”’)\]]*\z/

    attr_reader :lines, :page_count

    def initialize(pages)
      @page_count = pages.size

      @lines = pages.each_with_index.flat_map do |page_lines, page|
        page_lines.map { |line| Line.new(**line.to_h, page: page, opens_paragraph: false) }
      end

      @text_size = @lines.map(&:size).tally.max_by(&:last)&.first || 0
      mark_paragraphs
    end

    def heading_continues?(heading, line)
      heading.page == line.page && heading.size > @text_size + 1 && (heading.size - line.size).abs < 0.5 && !Heading.line?(line.text, large: line.large)
    end

    def lines_on(page)
      @lines[index_of(page)...index_of(page + 1)]
    end

    def first_line_of(page, below: nil)
      first = index_of(page)
      found = below && (first...index_of(page + 1)).bsearch { |index| @lines[index].y <= below + @lines[index].size }
      index = found || first
      index if index < @lines.size
    end

    def heading_on(title, page)
      Heading.keys(title).each do |key|
        found = headings.fetch(key, []).bsearch { |index| @lines[index].page >= page }
        return start_of_heading(found) if found && @lines[found].page == page
      end

      nil
    end

    def pages_headed(title)
      @pages_headed ||= {}
      @pages_headed[title] ||= begin
        key = Heading.keys(title).find { |candidate| headings.key?(candidate) }
        headings.fetch(key, []).map { |index| @lines[index].page }.uniq
      end
    end

    def text(range)
      @vocabulary ||= Prose.vocabulary(@lines)
      Prose.paragraphs(@lines[range], @vocabulary)
    end

    private

      def index_of(page)
        @lines.bsearch_index { |line| line.page >= page } || @lines.size
      end

      def start_of_heading(index)
        numbered_above = index.positive? && @lines[index - 1].page == @lines[index].page && Heading.bare?(@lines[index - 1].text)
        numbered_above ? index - 1 : index
      end

      def ends_sentence?(line)
        SENTENCE_END.match?(line.text.last(8))
      end

      def headings
        @headings ||= begin
          keyed = @lines.map { |line| [ line.page, Heading.key(line.text) ] }

          keyed.each_index.with_object({}) do |index, found|
            joined = +""

            keyed[index, HEADING_LINES].each do |page, key|
              break if page != keyed[index].first

              joined << key
              break if joined.length > MAX_HEADING_LENGTH

              (found[joined.dup] ||= []) << index unless joined.empty?
            end
          end
        end
      end

      def mark_paragraphs
        return if @lines.empty?

        @lefts = margins { |lines| commonest_left(lines) }
        @rights = margins { |lines| lines.map(&:right).sort[(lines.size * 0.9).floor] }
        @pitch = typical_pitch
        @lines = [ nil, *@lines ].each_cons(2).map { |previous, line| line.with(opens_paragraph: opens_paragraph?(previous, line)) }
      end

      def commonest_left(lines)
        lines.map { |line| line.x.round }.tally.max_by(&:last).first
      end

      def margins
        @lines.group_by { |line| line.page.odd? }.transform_values { |lines| yield lines }
      end

      def typical_pitch
        gaps = @lines.each_cons(2).filter_map do |above, below|
          gap = above.y - below.y
          gap if above.page == below.page && gap.positive? && gap < below.size * 3
        end

        gaps.sort[gaps.size / 2] || 0
      end

      def opens_paragraph?(previous, line)
        return true unless previous
        return false if Prose.broken_word?(previous.text)
        return false if heading?(previous) && heading_continues?(previous, line)
        return true if heading?(previous) || heading?(line) || (previous.size - line.size).abs > 1
        return true if indented_after?(previous, line)

        if previous.page == line.page
          previous.y - line.y > @pitch * 1.4
        else
          room_for_next_word?(previous, line) && ends_sentence?(previous)
        end
      end

      def heading?(line)
        Heading.line?(line.text, large: line.large)
      end

      def room_for_next_word?(previous, line)
        word = (line.right - line.x) * (line.text[/\A\S+/].to_s.length + 1) / line.text.length
        previous.right + word < @rights[previous.page.odd?] - previous.size * 0.5
      end

      def indented_after?(previous, line)
        indent = line.x - @lefts[line.page.odd?]
        return false unless indent > line.size * 0.8

        indent - (previous.x - @lefts[previous.page.odd?]) > line.size * 0.8 || ends_sentence?(previous)
      end
  end
end
