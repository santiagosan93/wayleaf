module Pdf
  module Bookmarks
    def self.starts(document, body)
      chosen(document.bookmarks, 0, nil).filter_map { |bookmark, depth, part| start(bookmark, depth, part, body) }
    end

    def self.chosen(siblings, depth, part)
      alone = siblings.reject { |sibling| FrontOrBackMatter.aside?(sibling.title) }.one?

      siblings.flat_map do |bookmark|
        within = Heading::DIVIDER.match?(bookmark.title) ? bookmark.title : part
        inner = container?(bookmark, alone) ? chosen(bookmark.children, depth + 1, within) : []
        [ [ bookmark, depth, part ], *inner ]
      end
    end

    def self.container?(bookmark, alone)
      return false if bookmark.children.empty? || Heading.numbered?(bookmark.title)

      alone || Heading::DIVIDER.match?(bookmark.title) || bookmark.children.any? { |child| Heading.numbered?(child.title) }
    end

    def self.start(bookmark, depth, part, body)
      return unless bookmark.page && bookmark.title.present? && (0...body.page_count).cover?(bookmark.page)

      line = body.heading_on(bookmark.title, bookmark.page) || body.first_line_of(bookmark.page, below: bookmark.top)
      Start.new(title: bookmark.title, line: line, depth: depth, part: part) if line
    end

    private_class_method :chosen, :container?, :start
  end
end
