module Epub
  class Package
    COVER_TYPES = %w[ image/jpeg image/png image/gif image/webp ].freeze
    HTML_TYPES = %w[ application/xhtml+xml text/html ].freeze
    MAX_COVER_BYTES = 10.megabytes
    MAX_COVER_PIXELS = 25_000_000
    COVER_PREVIEW = [ 400, 600 ].freeze
    GUTENBERG_IDENTIFIER = %r{\Ahttps?://(?:www\.)?gutenberg\.org/(\d{1,9})/?\z}

    Item = Data.define(:id, :path, :media_type, :properties)

    def initialize(archive)
      @archive = archive
      @path = find_package_path
      @document = archive.xml(@path) || raise(Unreadable, "This EPUB has no readable package file.")
      @directory = File.dirname(@path)
    end

    def title
      first_text("//metadata/title").presence || "Untitled book"
    end

    def author
      first_text("//metadata/creator").presence
    end

    def gutenberg_id
      @document.xpath("//metadata/identifier").each do |identifier|
        match = GUTENBERG_IDENTIFIER.match(identifier.text.strip)
        return match[1].to_i if match
      end

      nil
    end

    def spine_paths
      @spine_paths ||= @document.xpath("//spine/itemref").filter_map do |itemref|
        item = manifest[itemref["idref"]]
        item.path if item && HTML_TYPES.include?(item.media_type)
      end
    end

    def nav_path
      manifest.values.find { |item| item.properties.include?("nav") }&.path
    end

    def ncx_path
      spine_toc = manifest[@document.at_xpath("//spine")&.[]("toc")]
      (spine_toc || manifest.values.find { |item| item.media_type == "application/x-dtbncx+xml" })&.path
    end

    def cover
      item = cover_item
      return nil unless item && COVER_TYPES.include?(item.media_type)

      bytes = @archive.read(item.path, markup: false)
      return nil if bytes.nil? || bytes.bytesize > MAX_COVER_BYTES

      content_type = Marcel::MimeType.for(StringIO.new(bytes))
      return nil unless COVER_TYPES.include?(content_type) && decodable?(bytes)

      Books::Cover.new(bytes: bytes, content_type: content_type)
    end

    private

      def decodable?(bytes)
        header = Vips::Image.new_from_buffer(bytes, "")
        return false unless header.width.positive? && header.height.positive? && header.width * header.height <= MAX_COVER_PIXELS

        Vips::Image.thumbnail_buffer(bytes, COVER_PREVIEW.first, height: COVER_PREVIEW.last, size: :down).write_to_memory
        true
      rescue Vips::Error
        false
      end

      def manifest
        @manifest ||= @document.xpath("//manifest/item").each_with_object({}) do |node, items|
          path = Archive.resolve(@directory, node["href"])
          next unless path

          items[node["id"]] = Item.new(id: node["id"], path: path, media_type: node["media-type"].to_s, properties: node["properties"].to_s.split)
        end
      end

      def cover_item
        manifest.values.find { |item| item.properties.include?("cover-image") } ||
          manifest[@document.at_xpath("//metadata/meta[@name='cover']")&.[]("content")]
      end

      def first_text(xpath)
        @document.xpath(xpath).map { |node| node.text.squish }.find(&:present?).to_s
      end

      def find_package_path
        container = @archive.xml("META-INF/container.xml") || raise(Unreadable, "This file isn't a valid EPUB.")
        path = container.at_xpath("//rootfile")&.[]("full-path")
        raise Unreadable, "This file isn't a valid EPUB." if path.blank?

        Pathname.new(path).cleanpath.to_s
      end
  end
end
