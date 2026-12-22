module Books
  class Add
    MAX_UPLOAD_BYTES = 50.megabytes

    class Invalid < Epub::Error; end

    def self.call(grown_up:, file:)
      new(grown_up, file).call
    end

    def initialize(grown_up, file)
      @grown_up = grown_up
      @file = file
    end

    def call
      raise Invalid, "Choose an EPUB file to upload." unless @file.respond_to?(:path)
      raise Invalid, "That file is larger than 50 MB." if @file.size > MAX_UPLOAD_BYTES

      epub = Epub::Reader.read(@file.path)
      book = catalog_copy(epub) || create_book(epub)
      @grown_up.shelve!(book)
    end

    private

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
