module Pdf
  module Bookmarks
    def self.starts(document, body)
      chosen(document.bookmarks, 0, nil, body.page_count, body.page_count).filter_map { |bookmark, depth, part| start(bookmark, depth, part, body) }
    end

    def self.chosen(siblings, depth, part, finish, page_count)
      siblings.each_with_index.flat_map do |bookmark, index|
        within = Heading::DIVIDER.match?(bookmark.title) ? bookmark.title : part
        following = siblings.drop(index + 1).find(&:page)&.page || finish
        inner = container?(bookmark, following, page_count) ? chosen(bookmark.children, depth + 1, within, following, page_count) : []
        [ [ bookmark, depth, part ], *inner ]
      end
    end

    def self.container?(bookmark, finish, page_count)
      return false if bookmark.children.empty? || Heading.numbered?(bookmark.title)

      most_of_book?(bookmark, finish, page_count) || Heading::DIVIDER.match?(bookmark.title) || bookmark.children.any? { |child| Heading.numbered?(child.title) }
    end

    def self.most_of_book?(bookmark, finish, page_count)
      first = [ bookmark, *bookmark.children ].find(&:page)&.page
      first && (finish - first) * 2 > page_count
    end

    def self.start(bookmark, depth, part, body)
      return unless bookmark.page && bookmark.title.present? && (0...body.page_count).cover?(bookmark.page)

      line = body.heading_on(bookmark.title, bookmark.page) || body.first_line_of(bookmark.page, below: bookmark.top)
      Start.new(title: bookmark.title, line: line, depth: depth, part: part) if line
    end

    private_class_method :chosen, :container?, :most_of_book?, :start
  end
end
