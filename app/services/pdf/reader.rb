module Pdf
  class Reader
    MIN_PAGE_CHARS = 100
    MIN_TEXT_PAGE_SHARE = 0.3

    def self.read(path, filename: File.basename(path))
      new(path, filename).read
    rescue Books::Error
      raise
    rescue StandardError, SystemStackError => error
      Rails.logger.error("[Pdf::Reader] #{error.class}: #{error.message}")
      raise Unreadable.because("damaged")
    end

    private_class_method :new

    def initialize(path, filename)
      @path = path
      @filename = filename
    end

    def read
      document = ChildProcess.read(@path)
      pages = Furniture.strip(document.pages)
      raise Unreadable.because("scanned") if scanned?(pages)

      metadata = Metadata.new(document, @filename)

      Books::Contents.new(
        title: Books.clip(metadata.title),
        author: Books.clip(metadata.author),
        gutenberg_id: nil,
        cover: nil,
        entries: Chapters.entries(document, Body.new(pages))
      )
    end

    private

      def scanned?(pages)
        with_text = pages.count { |lines| characters(lines) >= MIN_PAGE_CHARS }
        with_text.zero? || with_text < pages.size * MIN_TEXT_PAGE_SHARE
      end

      def characters(lines)
        lines.sum { |line| line.text.length }
      end
  end
end
