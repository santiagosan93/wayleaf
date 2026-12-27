module Books
  class Add
    MAX_UPLOAD_BYTES = 50.megabytes

    class Invalid < Books::Error; end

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
      raise Invalid, "Choose an EPUB or PDF file to upload." unless @file.respond_to?(:path)
      raise Invalid, "That file is larger than 50 MB." if @file.size > MAX_UPLOAD_BYTES

      book = sent_before || add_file
      book.publish! if @public
      @grown_up.shelve!(book)
    end

    private

      def add_file
        format = Format.of(@file.path) || raise(Invalid, "That file isn't an EPUB or a PDF.")
        contents = format.read(@file)
        catalog_copy(contents) || create_book(contents, format)
      end

      def sent_before
        Book.find_by(uploader: @grown_up, creation_token: creation_token) if creation_token
      end

      def creation_token
        return if @token.blank?

        @creation_token ||= Digest::SHA256.hexdigest([ @token, Digest::SHA256.file(@file.path).hexdigest ].to_json)
      end

      def catalog_copy(contents)
        Book.catalog.find_by(gutenberg_id: contents.gutenberg_id) if contents.gutenberg_id
      end

      def create_book(contents, format)
        Book.transaction do
          book = Book.create!(title: contents.title, author: contents.author, gutenberg_id: contents.gutenberg_id, uploader: @grown_up, creation_token: creation_token, public: @public)
          Chapter.insert_all(chapter_rows(book, contents)) if contents.entries.any?
          attach_files(book, contents, format)
          book
        end
      rescue ActiveRecord::RecordNotUnique
        sent_before || catalog_copy(contents) || raise
      end

      def chapter_rows(book, contents)
        contents.entries.each.with_index(1).map do |entry, position|
          { book_id: book.id, position: position, title: entry.title, text: entry.text }
        end
      end

      def attach_files(book, contents, format)
        cover = contents.cover
        book.cover.attach(io: StringIO.new(cover.bytes), filename: "cover.#{cover.content_type.split('/').last}", content_type: cover.content_type) if cover
        book.source_file.attach(io: File.open(@file.path, "rb"), filename: "#{book.title.parameterize.presence || 'book'}.#{format.extension}", content_type: format.content_type)
      end
  end
end
