module Books
  class Add
    MAX_UPLOAD_BYTES = 50.megabytes

    class Invalid < Epub::Error; end

    def self.call(grown_up:, file:, token: nil, public: false)
      new(grown_up, file, token, public).call
    end

    def initialize(grown_up, file, token, public)
      @grown_up = grown_up
      @file = file
      @token = token
      @public = public
    end

    def call
      raise Invalid, "Choose an EPUB file to upload." unless @file.respond_to?(:path)
      raise Invalid, "That file is larger than 50 MB." if @file.size > MAX_UPLOAD_BYTES

      epub = Epub::Reader.read(@file.path)
      book = sent_before || catalog_copy(epub) || create_book(epub)
      book.publish! if @public
      @grown_up.shelve!(book)
    end

    private

      def sent_before
        Book.find_by(uploader: @grown_up, creation_token: creation_token) if creation_token
      end

      def creation_token
        return if @token.blank?

        @creation_token ||= Digest::SHA256.hexdigest([ @token, Digest::SHA256.file(@file.path).hexdigest ].to_json)
      end

      def catalog_copy(epub)
        Book.catalog.find_by(gutenberg_id: epub.gutenberg_id) if epub.gutenberg_id
      end

      def create_book(epub)
        Book.transaction do
          book = Book.create!(title: epub.title, author: epub.author, gutenberg_id: epub.gutenberg_id, uploader: @grown_up, creation_token: creation_token, public: @public)
          Chapter.insert_all(chapter_rows(book, epub)) if epub.entries.any?
          attach_files(book, epub)
          book
        end
      rescue ActiveRecord::RecordNotUnique
        sent_before || catalog_copy(epub) || raise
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
