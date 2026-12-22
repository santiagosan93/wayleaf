require "zip"

module Epub
  class Archive
    MAX_ENTRIES = 5_000
    MAX_TOTAL_BYTES = 40.megabytes
    MAX_MARKUP_BYTES = 6.megabytes
    MAX_ENTRY_BYTES = 10.megabytes
    XML_OPTIONS = Nokogiri::XML::ParseOptions::RECOVER | Nokogiri::XML::ParseOptions::NONET

    def self.open(path)
      zip = Zip::File.open(path)
      yield new(zip)
    rescue Zip::Error
      raise Unreadable, "This file isn't a valid EPUB."
    ensure
      zip&.close
    end

    def self.resolve(directory, reference)
      path = URI.decode_uri_component(reference.to_s.split("#").first.to_s)
      Pathname.new(File.join(directory, path)).cleanpath.to_s
    rescue ArgumentError
      nil
    end

    def initialize(zip)
      @entries = zip.entries.reject(&:directory?).index_by(&:name)
      @read_bytes = 0
      @markup_bytes = 0
      check_limits(zip)
    end

    def exist?(name)
      @entries.key?(name)
    end

    def read(name, max_bytes: MAX_ENTRY_BYTES, markup: true)
      entry = @entries[name]
      return nil unless entry

      limit = [ max_bytes, MAX_ENTRY_BYTES ].min
      data = entry.get_input_stream { |stream| stream.read(limit + 1) }.to_s
      @read_bytes += data.bytesize
      @markup_bytes += data.bytesize if markup
      raise Unreadable, "This EPUB is too large to read." if data.bytesize > limit || @read_bytes > MAX_TOTAL_BYTES || @markup_bytes > MAX_MARKUP_BYTES

      data
    end

    def xml(name)
      data = read(name)
      return nil unless data

      document = Nokogiri::XML(data, nil, nil, XML_OPTIONS)
      raise Unreadable, "This EPUB uses features Wayleaf doesn't accept." if document.internal_subset&.children&.any?

      document.remove_namespaces!
      document.root ? document : nil
    rescue Nokogiri::XML::SyntaxError
      raise Malformed, "This file isn't a valid EPUB."
    end

    private

      def check_limits(zip)
        raise Unreadable, "This EPUB has too many files." if zip.entries.size > MAX_ENTRIES
        raise Unreadable, "This EPUB is too large to read." if zip.entries.sum(&:size) > MAX_TOTAL_BYTES
        raise Unreadable, "This EPUB has unsafe file paths." if zip.entries.any? { |entry| unsafe_name?(entry.name) }
      end

      def unsafe_name?(name)
        name.start_with?("/") || name.include?("\\") || name.split("/").include?("..")
      end
  end
end
