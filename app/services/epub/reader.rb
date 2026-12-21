module Epub
  class Reader
    FONT_OBFUSCATION = %w[
      http://www.idpf.org/2008/embedding
      http://ns.adobe.com/pdf/enc#RC
    ].freeze

    MAX_ENTRIES = 500
    MAX_SPINE_FILE_BYTES = 5.megabytes
    MAX_TEXT_CHARS = 5_000_000
    MAX_TITLE_LENGTH = 200
    END_MARKER = /(?:\*\*\* ?)?END OF (?:THE|THIS) PROJECT GUTENBERG EBOOK/i
    REFUSAL = "Wayleaf couldn't read this EPUB."

    def self.read(path)
      new(path).read
    rescue Error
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
        raise Unreadable, "This EPUB's chapter list is too long to check." if targets.size > MAX_ENTRIES

        Book.new(
          title: clip(package.title),
          author: clip(package.author),
          gutenberg_id: package.gutenberg_id,
          cover: package.cover,
          entries: entries_for(archive, package, targets)
        )
      end
    end

    private

      def clip(text)
        text&.squish&.truncate(MAX_TITLE_LENGTH, separator: " ")
      end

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
          raise Unreadable, "This book has too much text for Wayleaf to read." if extractor.text.length > MAX_TEXT_CHARS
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
          Entry.new(title: clip(target.title), text: body)
        end
      end
  end
end
