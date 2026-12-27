module Pdf
  Document = Data.define(:title, :author, :pages, :bookmarks) do
    def self.parse(data)
      pages = Line.parse_pages(data.fetch("pages"))
      new(title: data["title"], author: data["author"], pages: pages, bookmarks: Bookmark.parse_list(data.fetch("bookmarks")))
    end
  end

  Line = Data.define(:text, :x, :y, :right, :size, :large) do
    def self.parse_pages(pages)
      sizes = pages.flatten(1).map(&:last)
      large = sizes.tally.max_by(&:last)&.first.to_f * Heading::LARGER_THAN_TEXT

      pages.map do |lines|
        lines.map { |values| new(*values, values.last >= large) }
      end
    end
  end

  Bookmark = Data.define(:title, :page, :top, :children) do
    def self.parse_list(list)
      list.map { |title, page, top, children| new(title: title, page: page, top: top, children: parse_list(children)) }
    end
  end
end
