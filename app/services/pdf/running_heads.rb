module Pdf
  class RunningHeads
    NUMBER_BEFORE = /\A\d{1,4}[^[:alnum:]]+/
    NUMBER_AFTER = /[^[:alnum:]]+\d{1,4}[^[:alnum:]]*\z/
    FOLLOWING_LINES = 2

    Mention = Data.define(:line, :page, :title, :part, :chapter, :repeated, :following) do
      def height
        line.y.round
      end

      def same_chapter?(other)
        [ part, chapter ] == [ other.part, other.chapter ]
      end

      def numbered?
        title != line.text
      end

      def likely_heading
        [ -line.size, repeated || numbered? ? 1 : 0, page, -following.size, line.y ]
      end

      def names?(other)
        Heading.key([ title, *following ].join).start_with?(Heading.key(other.title))
      end

      def set_like?(other)
        [ line.text, line.size, height ] == [ other.line.text, other.line.size, other.height ]
      end
    end

    def initialize(pages, &repeated)
      @repeated = repeated
      @mentions = pages.each_with_index.flat_map { |lines, page| mentions_on(page, lines) }
      @by_page = @mentions.group_by(&:page)
    end

    def verdicts
      running = @mentions.partition(&:chapter).flat_map { |mentions| running(mentions) }.to_set.compare_by_identity
      @mentions.each_with_object({}.compare_by_identity) { |mention, verdicts| verdicts[mention.line] = running.include?(mention) }
    end

    private

      def mentions_on(page, lines)
        lines.each_with_index.filter_map do |line, index|
          title = title(line.text)
          next unless title

          @part = Heading.opening(title) if Heading.part?(title)
          chapter = Heading.opening(title) unless Heading.part?(title)
          Mention.new(line: line, page: page, title: title, part: @part, chapter: chapter, repeated: @repeated.call(line, page), following: lines[index + 1, FOLLOWING_LINES].map(&:text))
        end
      end

      def title(text)
        unnumbered = text.sub(NUMBER_BEFORE, "")
        [ unnumbered.sub(NUMBER_AFTER, ""), unnumbered ].find { |candidate| heading?(candidate) || (candidate != text && Heading::CHAPTER.match?(candidate)) }
      end

      def heading?(text)
        Heading.line?(text) || Heading.part?(text)
      end

      def running(mentions)
        runs = mentions.chunk_while { |above, below| above.same_chapter?(below) }.to_a
        runs.flat_map { |run| running_in(run, first: run.equal?(runs.first)) }
      end

      def running_in(run, first:)
        heading = run.min_by(&:likely_heading)
        others = run.reject { |mention| mention.equal?(heading) || another_heading?(mention, heading, run) }
        others.any? && heading.repeated && !first && !follows_another_chapter?(heading) ? run : others
      end

      def another_heading?(mention, heading, run)
        return run.size < Furniture::MIN_PAGES if mention.set_like?(heading)

        !mention.repeated && !mention.numbered? && !heading.names?(mention)
      end

      def follows_another_chapter?(mention)
        @by_page.fetch(mention.page - 1, []).any? { |other| other.height == mention.height && !other.same_chapter?(mention) }
      end
  end
end
