module Books
  Format = Data.define(:signature, :extension, :content_type, :reading) do
    def self.of(path)
      start = File.binread(path, 1_024).to_s
      Format::ALL.find { |format| format.signature.match?(start) }
    end

    def read(file)
      reading.call(file)
    end
  end

  Format::ALL = [
    Format.new(signature: /\APK/n, extension: "epub", content_type: "application/epub+zip", reading: ->(file) { Epub::Reader.read(file.path) }),
    Format.new(signature: /%PDF-/n, extension: "pdf", content_type: "application/pdf", reading: ->(file) { Pdf::Reader.read(file.path, filename: file.original_filename) })
  ].freeze
end
