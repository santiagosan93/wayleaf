module Pdf
  module ContentsPage
    Item = Data.define(:title, :number)

    TITLE = /\A(?:table of )?contents\z/i
    ENTRY = /\A(?<title>.*?[[:alpha:]].*?)(?:(?:[[:space:]]*\.){2,}[[:space:]]*|[[:space:]]+)(?<number>\d{1,4})\z/
    SEARCHED_PAGES = 40
    MAX_LINE_LENGTH = 200

    def self.starts(body)
      contents = pages(body)
      items = contents.flat_map { |page| items_on(body, page) }.first(Books::MAX_ENTRIES + 1)
      offset = offset(items, contents, body)
      return [] unless offset

      items.filter_map { |item| start(item, offset, body) }
    end

    def self.pages(body)
      searched = 0...[ SEARCHED_PAGES, body.page_count ].min
      first = searched.find { |page| titled?(body, page) }
      return [] unless first

      following = (first + 1...body.page_count).take_while { |page| mostly_entries?(body, page) }
      [ first, *following ]
    end

    def self.lines_outside(body)
      contents = pages(body).to_set
      body.lines.each_index.reject { |index| contents.include?(body.lines[index].page) }
    end

    def self.titled?(body, page)
      body.lines_on(page).any? { |line| TITLE.match?(line.text) }
    end

    def self.mostly_entries?(body, page)
      found = items_on(body, page).size
      found >= 2 && found * 2 >= body.lines_on(page).size
    end

    def self.items_on(body, page)
      pending = nil

      body.lines_on(page).each_with_object([]) do |line, items|
        match = line.text.length <= MAX_LINE_LENGTH && !Heading.bare?(line.text) && ENTRY.match(line.text)

        if match
          title = continues?(pending, line) ? "#{pending.text} #{match[:title]}" : match[:title]
          items << Item.new(title: title, number: match[:number].to_i)
          pending = nil
        else
          pending = (line unless TITLE.match?(line.text) || line.text.length > MAX_LINE_LENGTH)
        end
      end
    end

    def self.continues?(pending, line)
      return false unless pending

      Heading.bare?(pending.text) || (line.x - pending.x > 2 && !Heading::DIVIDER.match?(pending.text))
    end

    def self.offset(items, contents, body)
      votes = items.flat_map { |item| offsets(item, contents, body) }.tally
      offset, count = votes.max_by { |candidate, votes_for| [ votes_for, -candidate.abs ] }
      offset if count && count >= [ 2, items.size.fdiv(2).ceil ].max
    end

    def self.offsets(item, contents, body)
      (body.pages_headed(item.title) - contents).map { |page| page - item.number }
    end

    def self.start(item, offset, body)
      page = item.number + offset
      return unless (0...body.page_count).cover?(page)

      line = body.heading_on(item.title, page) || body.heading_on(item.title, page + 1) || body.heading_on(item.title, page - 1) || body.first_line_of(page)
      Start.new(title: item.title, line: line, depth: 0, part: nil) if line
    end

    private_class_method :titled?, :mostly_entries?, :items_on, :continues?, :offset, :offsets, :start
  end
end
