module Pdf
  module Chapters
    FINDERS = [ Bookmarks, ContentsPage, Headings ].freeze

    def self.entries(document, body)
      starts = find(document, body)
      raise Unreadable.because("no_chapters") unless starts
      raise Unreadable.because("too_many_chapters") if starts.size > Books::MAX_ENTRIES

      finishes = starts.drop(1).map(&:line) << body.lines.size
      entries = told_apart(starts, body).zip(finishes).map { |start, finish| entry(start.title, body, start.line...finish) }
      starts.first.line.zero? ? entries : [ entry(Books::OPENING_TITLE, body, 0...starts.first.line), *entries ]
    end

    def self.told_apart(starts, body)
      numbers = starts.filter_map { |start| Heading.number(start.title) }
      return starts if numbers.uniq.size == numbers.size

      parts = part_lines(body)
      starts.map { |start| start.with(title: with_part(start, parts, body)) }
    end

    def self.with_part(start, parts, body)
      part = Heading.number(start.title) && (start.part || part_before(start.line, parts, body))
      part ? "#{part}, #{start.title}" : start.title
    end

    def self.part_lines(body)
      contents = ContentsPage.pages(body).to_set
      body.lines.each_index.select { |index| Heading.part?(body.lines[index].text) && !contents.include?(body.lines[index].page) }
    end

    def self.part_before(line, parts, body)
      earlier = parts.bsearch_index { |index| index >= line } || parts.size
      body.lines[parts[earlier - 1]].text if earlier.positive?
    end

    def self.find(document, body)
      FINDERS.lazy.filter_map { |finder| usable(finder.starts(document, body), body) }.first
    end

    def self.usable(starts, body)
      distinct = starts.sort_by { |start| [ start.line, -start.depth ] }.uniq(&:line)
      pages = distinct.reject { |start| aside?(start.title) }.map { |start| body.lines[start.line].page }
      distinct if pages.uniq.size >= 2
    end

    def self.aside?(title)
      FrontOrBackMatter.aside?(title) || Heading::DIVIDER.match?(title) || title.match?(/\Apage \d+\z/i)
    end

    def self.entry(title, body, range)
      Books::Entry.new(title: Books.clip(title), text: body.text(range))
    end

    private_class_method :told_apart, :with_part, :part_lines, :part_before, :find, :usable, :aside?, :entry
  end
end
