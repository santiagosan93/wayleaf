module Books
  class Add
    def self.call(grown_up:, file:)
      new(grown_up, file).call
    end

    def initialize(grown_up, file)
      @grown_up = grown_up
      @file = file
    end

    def call
      epub = Epub::Reader.read(@file.path)
      book = catalog_copy(epub) || create_book(epub)
      shelve(book)
    end

    private

      def shelve(book)
        @grown_up.grown_up_books.find_or_create_by!(book: book)
      rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
        @grown_up.grown_up_books.find_by!(book: book)
      end

      def catalog_copy(epub)
        Book.catalog.find_by(gutenberg_id: epub.gutenberg_id) if epub.gutenberg_id
      end

      def create_book(epub)
        Book.transaction do
          book = Book.create!(title: epub.title, author: epub.author, gutenberg_id: epub.gutenberg_id, uploader: @grown_up)
          Chapter.insert_all(chapter_rows(book, epub)) if epub.entries.any?
          attach_files(book, epub)
          book
        end
      rescue ActiveRecord::RecordNotUnique
        catalog_copy(epub) || raise
      end

      def chapter_rows(book, epub)
        epub.entries.each.with_index(1).map do |entry, position|
          { book_id: book.id, position: position, title: entry.title, text: entry.text }
        end
      end

      def attach_files(book, epub)
        if epub.cover
          book.cover.attach(io: StringIO.new(epub.cover.bytes), filename: "cover.#{epub.cover.content_type.split('/').last}", content_type: epub.cover.content_type)
        end
        book.source_file.attach(io: File.open(@file.path, "rb"), filename: "#{book.title.parameterize.presence || 'book'}.epub", content_type: "application/epub+zip")
      end
  end
end
