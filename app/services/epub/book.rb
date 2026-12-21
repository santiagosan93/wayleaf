module Epub
  Book = Data.define(:title, :author, :gutenberg_id, :cover, :entries)
  Cover = Data.define(:bytes, :content_type)
  Entry = Data.define(:title, :text)
end
