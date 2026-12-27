module Pdf
  module Bookmarks
    def self.starts(document, body)
      chosen(document.bookmarks, 0, nil, body.page_count, body).filter_map { |bookmark, depth, part| start(bookmark, depth, part, body) }
    end

    def self.chosen(siblings, depth, part, finish, body)
      siblings.each_with_index.flat_map do |bookmark, index|
        within = Heading::DIVIDER.match?(bookmark.title) ? bookmark.title : part
        ends = siblings.drop(index + 1).filter_map(&:page).first || finish
        inner = container?(bookmark, ends, body) ? chosen(bookmark.children, depth + 1, within, ends, body) : []
        [ [ bookmark, depth, part ], *inner ]
      end
    end

    def self.container?(bookmark, ends, body)
      return false if bookmark.children.empty? || Heading.numbered?(bookmark.title)

      whole_book?(bookmark, ends, body) || Heading::DIVIDER.match?(bookmark.title) || bookmark.children.any? { |child| Heading.numbered?(child.title) }
    end

    def self.whole_book?(bookmark, ends, body)
      starts = [ bookmark, *bookmark.children ].filter_map(&:page).first
      starts && (ends - starts) * 2 > body.page_count
    end

    def self.start(bookmark, depth, part, body)
      return unless bookmark.page && bookmark.title.present? && (0...body.page_count).cover?(bookmark.page)

      line = body.heading_on(bookmark.title, bookmark.page) || body.first_line_of(bookmark.page, below: bookmark.top)
      Start.new(title: bookmark.title, line: line, depth: depth, part: part) if line
    end

    private_class_method :chosen, :container?, :whole_book?, :start
  end
end
