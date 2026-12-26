module Epub
  class Reader
    FONT_OBFUSCATION = %w[
      http://www.idpf.org/2008/embedding
      http://ns.adobe.com/pdf/enc#RC
    ].freeze

    MAX_SPINE_FILE_BYTES = 5.megabytes
    END_MARKER = /(?:\*\*\* ?)?END OF (?:THE|THIS) PROJECT GUTENBERG EBOOK/i
    REFUSAL = "Wayleaf couldn't read this EPUB."

    def self.read(path)
      new(path).read
    rescue Books::Error
      raise
    rescue StandardError, SystemStackError => error
      Rails.logger.error("[Epub::Reader] #{error.class}: #{error.message}")
      raise Unreadable, REFUSAL
    end

    private_class_method :new

    def initialize(path)
      @path = path
    end

    def read
      Archive.open(@path) do |archive|
        reject_drm(archive)
        package = Package.new(archive)
        targets = TableOfContents.new(archive, package).targets
        raise Unreadable, "Wayleaf couldn't find a chapter list in this EPUB." if targets.empty?
        raise Unreadable, "This EPUB's chapter list is too long to check." if targets.size > Books::MAX_ENTRIES

        Books::Contents.new(
          title: Books.clip(package.title),
          author: Books.clip(package.author),
          gutenberg_id: package.gutenberg_id,
          cover: package.cover,
          entries: entries_for(archive, package, targets)
        )
      end
    end

    private

      def reject_drm(archive)
        return unless archive.exist?("META-INF/encryption.xml")

        encryption = archive.xml("META-INF/encryption.xml")
        raise DrmLocked unless encryption

        algorithms = encryption.xpath("//EncryptedData").map { |data| data.at_xpath("EncryptionMethod")&.[]("Algorithm") }
        raise DrmLocked if algorithms.any? { |algorithm| FONT_OBFUSCATION.exclude?(algorithm) }
      rescue Malformed
        raise DrmLocked
      end

      def entries_for(archive, package, targets)
        extractor = TextExtractor.new

        documents = package.spine_paths.filter_map do |path|
          html = archive.read(path, max_bytes: MAX_SPINE_FILE_BYTES)
          [ path, html ] if html
        end

        offsets = documents.each_with_object({}) do |(path, html), found|
          found[path] = extractor.add(html)
          raise Unreadable, Books::TOO_MUCH_TEXT if extractor.text.length > Books::MAX_TEXT_CHARS
        end

        located = targets.filter_map do |target|
          within_file = offsets[target.path]
          start = within_file && (within_file[target.fragment] || within_file[nil])
          [ target, start ] if start
        end

        slice_text(extractor.text, located, trim_licence: package.gutenberg_id.present?)
      end

      def slice_text(text, located, trim_licence:)
        story_end = (trim_licence && text.index(END_MARKER)) || text.length
        boundaries = located.map(&:last).uniq.sort + [ text.length ]
        claimed = Set.new

        located.map do |target, start|
          finish = boundaries.find { |boundary| boundary > start }
          finish = [ finish, story_end ].min if start < story_end
          body = claimed.add?(start) ? TextExtractor.clean(text[start...finish]) : ""
          Books::Entry.new(title: Books.clip(target.title), text: body)
        end
      end
  end
end
