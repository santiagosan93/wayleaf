module Epub
  class Reader
    FONT_OBFUSCATION = %w[
      http://www.idpf.org/2008/embedding
      http://ns.adobe.com/pdf/enc#RC
    ].freeze

    MAX_ENTRIES = 500

    def self.read(path)
      new(path).read
    end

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
          title: package.title,
          author: package.author,
          gutenberg_id: package.gutenberg_id,
          cover: package.cover,
          entries: entries_for(archive, package, targets)
        )
      end
    end

    private

      def reject_drm(archive)
        encryption = archive.xml("META-INF/encryption.xml")
        return unless encryption

        algorithms = encryption.xpath("//EncryptedData").map { |data| data.at_xpath("EncryptionMethod")&.[]("Algorithm") }
        raise DrmLocked if algorithms.any? { |algorithm| FONT_OBFUSCATION.exclude?(algorithm) }
      end

      def entries_for(archive, package, targets)
        extractor = TextExtractor.new
        offsets = package.spine_paths.each_with_object({}) do |path, found|
          html = archive.read(path)
          found[path] = extractor.add(html) if html
        end

        located = targets.filter_map do |target|
          within_file = offsets[target.path]
          start = within_file && (within_file[target.fragment] || within_file[nil])
          [ target, start ] if start
        end

        slice_text(extractor.text, located)
      end

      def slice_text(text, located)
        boundaries = located.map(&:last).uniq.sort + [ text.length ]
        claimed = Set.new

        located.map do |target, start|
          finish = boundaries.find { |boundary| boundary > start }
          body = claimed.add?(start) ? TextExtractor.clean(text[start...finish]) : ""
          Entry.new(title: target.title, text: body)
        end
      end
  end
end
