module Pdf
  class Furniture
    EDGE_LINES = 2
    MIN_PAGES = 3
    MAX_PAGE_GAP = 2
    MAX_LENGTH = 100
    ROMAN_FOLIO = /\A[ivxl]+\z/
    LEADING_NUMBER = /\A[^[:alnum:]]*(\d{1,4})\b/
    TRAILING_NUMBER = /\b(\d{1,4})[^[:alnum:]]*\z/

    def self.strip(pages)
      new(pages).strip
    end

    def initialize(pages)
      @pages = pages
    end

    def strip
      @repeated = repeated_keys
      @running_heads = RunningHeads.new(@pages) { |line, page| repeated?(line, page) }.verdicts
      @pages.each_with_index.map { |lines, page| peel(peel(lines, page).reverse, page, bottom: true).reverse }
    end

    private

      def peel(lines, page, bottom: false)
        peeled = lines.first(EDGE_LINES).take_while { |line| furniture?(line, page, bottom) }.size
        lines.drop(peeled)
      end

      def furniture?(line, page, bottom)
        return true if bottom && ROMAN_FOLIO.match?(line.text)

        @running_heads.fetch(line) { repeated?(line, page) }
      end

      def repeated?(line, page)
        keys(line, page).any? { |key| @repeated.include?(key) }
      end

      def repeated_keys
        seen = Hash.new { |hash, key| hash[key] = [] }

        @pages.each_with_index do |lines, page|
          (lines.first(EDGE_LINES) | lines.last(EDGE_LINES)).each do |line|
            keys(line, page).each { |key| seen[key] << page }
          end
        end

        seen.select { |_, pages| close_together?(pages.uniq) }.keys.to_set
      end

      def close_together?(pages)
        pages.each_cons(MIN_PAGES).any? { |run| neighbours?(run) }
      end

      def neighbours?(run)
        run.each_cons(2).all? { |from, to| to - from <= MAX_PAGE_GAP }
      end

      def keys(line, page)
        return [] if line.text.length > MAX_LENGTH

        height = line.y.round
        number = folio(line.text)
        keys = [ [ :text, line.text.downcase, height, line.size ] ]
        keys << [ :folio, page - number, height, chapter_name(line) ] if number
        keys
      end

      def chapter_name(line)
        Heading.key(line.text.gsub(/\d/, "")) if Heading.number_line?(line.text, large: line.large)
      end

      def folio(text)
        counted = text.sub(Heading::CHAPTER, "").sub(/[[:space:]]+of[[:space:]]+\d+/i, "")
        (counted[LEADING_NUMBER, 1] || counted[TRAILING_NUMBER, 1])&.to_i
      end
  end
end
