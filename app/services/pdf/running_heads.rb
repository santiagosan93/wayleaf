module Pdf
  class RunningHeads
    NUMBER_BEFORE = /\A[^[:alnum:]]*\d{1,4}[^[:alnum:]]+/
    NUMBER_AFTER = /[^[:alnum:]]+\d{1,4}[^[:alnum:]]*\z/
    FOLLOWING_LINES = 2

    Mention = Data.define(:line, :page, :title, :chapter, :part, :repeated, :following) do
      def height
        line.y.round
      end

      def page_number?
        title != line.text
      end

      def heading_rank
        [ -line.size, repeated || page_number? ? 1 : 0, page, -following.size, line.y ]
      end

      def set_like?(other)
        [ line.text, line.size, height ] == [ other.line.text, other.line.size, other.height ]
      end
    end

    def initialize(pages, &repeated)
      @repeated = repeated
      @mentions = pages.each_with_index.flat_map { |lines, page| mentions_on(page, lines) }
      @chapters_at = @mentions.group_by { |mention| [ mention.page, mention.height ] }.transform_values { |mentions| mentions.map(&:chapter).uniq }
    end

    def verdicts
      verdicts = {}.compare_by_identity
      @mentions.each { |mention| verdicts[mention.line] = false }
      @mentions.partition(&:part).flat_map { |mentions| running(mentions) }.each { |mention| verdicts[mention.line] = true }
      verdicts
    end

    private

      def mentions_on(page, lines)
        lines.each_with_index.filter_map do |line, index|
          title = title(line)
          next unless title

          opening = Heading.opening(title)
          part = Heading.part?(title)
          @part = opening if part
          following = lines[index + 1, FOLLOWING_LINES].map(&:text)
          Mention.new(line: line, page: page, title: title, chapter: [ @part, opening ], part: part, repeated: @repeated.call(line, page), following: following)
        end
      end

      def title(line)
        unnumbered = line.text.sub(NUMBER_BEFORE, "")
        [ unnumbered.sub(NUMBER_AFTER, ""), unnumbered ].uniq.find { |candidate| Heading.any?(candidate, large: line.large) || (candidate != line.text && Heading::CHAPTER.match?(candidate)) }
      end

      def running(mentions)
        runs = mentions.chunk_while { |above, below| above.chapter == below.chapter }.to_a
        runs.flat_map { |run| running_in(run, first: run.equal?(runs.first)) }
      end

      def running_in(run, first:)
        heading = run.min_by(&:heading_rank)
        full_title = Heading.key([ heading.title, *heading.following ].join.first(Heading::MAX_LENGTH * 2))
        others = run.reject { |mention| mention.equal?(heading) || another_heading?(mention, heading, full_title, run) }
        others.any? && heading.repeated && !first && !follows_another_chapter?(heading) ? run : others
      end

      def another_heading?(mention, heading, full_title, run)
        return run.size < Furniture::MIN_PAGES if mention.set_like?(heading)

        !mention.repeated && !mention.page_number? && !full_title.start_with?(Heading.key(mention.title))
      end

      def follows_another_chapter?(mention)
        @chapters_at.fetch([ mention.page - 1, mention.height ], []).any? { |chapter| chapter != mention.chapter }
      end
  end
end
