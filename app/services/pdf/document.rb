module Pdf
  Document = Data.define(:title, :author, :pages, :bookmarks) do
    def self.parse(data)
      pages = data.fetch("pages").map { |lines| Line.parse_list(lines) }
      new(title: data["title"], author: data["author"], pages: pages, bookmarks: Bookmark.parse_list(data.fetch("bookmarks")))
    end
  end

  Line = Data.define(:text, :x, :y, :right, :size) do
    def self.parse_list(list)
      list.map { |values| new(*values) }
    end
  end

  Bookmark = Data.define(:title, :page, :top, :children) do
    def self.parse_list(list)
      list.map { |title, page, top, children| new(title: title, page: page, top: top, children: parse_list(children)) }
    end
  end
end
