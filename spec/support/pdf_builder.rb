require "tmpdir"

class PdfBuilder
  WORDS = "the children walked along the river and listened to the birds while the old lantern swung gently".split.freeze
  NUMBER_WORDS = %w[ One Two Three Four Five Six Seven Eight Nine Ten Eleven Twelve Thirteen Fourteen Fifteen Sixteen Seventeen Eighteen Nineteen Twenty Twenty-One ].freeze
  DEFAULT_CHAPTERS = [
    { title: "Chapter 1. The Beginning", body: "It was a quiet morning in the little house." },
    { title: "Chapter 2. The Middle", body: "Then a door opened at the top of the stairs." },
    { title: "Chapter 3. The End", body: "And so they all went home for their supper." }
  ].freeze

  def self.prose(sentences, from: 0)
    Array.new(sentences) { |index| "#{WORDS.rotate(from + index).join(' ').capitalize}." }.join(" ")
  end

  def initialize(chapters: DEFAULT_CHAPTERS, front: [], bookmarks: false, contents: false, header: nil, page_numbers: false,
                 info: { Title: "Tiny Tale", Author: "A. Writer" }, user_password: nil, owner_password: nil, padding: 6, new_pages: true,
                 page_offset: 0)
    @chapters = chapters
    @front = front
    @bookmarks = bookmarks
    @contents = contents
    @header = header
    @page_numbers = page_numbers
    @info = info
    @user_password = user_password
    @owner_password = owner_password
    @padding = padding
    @new_pages = new_pages
    @page_offset = page_offset
  end

  def write(name: "book.pdf")
    path = File.join(Dir.mktmpdir, name)
    File.binwrite(path, render)
    path
  end

  def outline_nodes(outline, nodes)
    builder = self

    nodes.each do |node|
      next outline.page(title: node[:title], destination: node[:page]) unless node[:children]

      outline.section(node[:title], destination: node[:page]) { builder.outline_nodes(outline, node[:children]) }
    end
  end

  def render
    document = Prawn::Document.new(page_size: "A5", margin: 50, info: @info)
    document.start_new_page if @contents

    draw_front(document)
    starts = draw_chapters(document)
    draw_contents(document, starts) if @contents
    draw_bookmarks(document, starts) if @bookmarks
    draw_header(document) if @header
    document.number_pages("<page>", at: [ 0, -20 ], width: document.bounds.width, align: :center) if @page_numbers
    encrypt(document)
    document.render
  end

  private

    def draw_front(document)
      @front.each_with_index do |entry, index|
        document.start_new_page unless index.zero?
        draw_section(document, entry)
      end
    end

    def draw_chapters(document)
      @chapters.each_with_index.map do |chapter, index|
        start_chapter(document, index)
        page = document.page_number
        draw_section(document, chapter)
        [ chapter[:title], page ]
      end
    end

    def start_chapter(document, index)
      return document.start_new_page if (@new_pages && index.positive?) || (index.zero? && (@front.any? || @contents))

      document.move_down(30) if index.positive?
    end

    def draw_section(document, entry)
      if entry[:title]
        document.text(entry[:title], size: 18, align: :center)
        document.move_down(24)
      end

      paragraphs(entry).each { |paragraph| draw_paragraph(document, paragraph) }
    end

    def draw_paragraph(document, paragraph)
      return document.start_new_page if paragraph == :new_page
      return document.text(paragraph, size: 11, indent_paragraphs: 18, leading: 2) unless paragraph.is_a?(Hash)

      document.move_down(12)
      document.text(paragraph[:large], size: 16)
      document.move_down(12)
    end

    def paragraphs(entry)
      entry[:paragraphs] || [ entry[:body], *Array.new(@padding) { |index| self.class.prose(3, from: index * 5 + entry[:body].to_s.length) } ]
    end

    def draw_contents(document, starts)
      document.go_to_page(1)
      document.move_cursor_to(document.bounds.top)
      document.text("Contents", size: 16, align: :center)
      document.move_down(20)

      starts.each do |title, page|
        document.text("#{title} #{'. ' * 8}#{page - @page_offset}", size: 11, leading: 6)
      end
    end

    def draw_bookmarks(document, starts)
      nodes = @bookmarks == true ? starts.map { |title, page| { title: title, page: page } } : @bookmarks
      builder = self
      document.outline.define { builder.outline_nodes(self, nodes) }
    end

    def draw_header(document)
      document.repeat(:all) { document.draw_text(@header, at: [ 0, document.bounds.top + 20 ], size: 9) }
    end

    def encrypt(document)
      return unless @user_password || @owner_password

      document.encrypt_document(user_password: @user_password.to_s, owner_password: @owner_password || :random)
    end
end

class RawPdf
  def self.write(objects, trailer: "")
    data = "%PDF-1.6\n".b

    offsets = objects.each.with_index(1).map do |body, number|
      offset = data.bytesize
      data << "#{number} 0 obj\n".b << body.b << "\nendobj\n".b
      offset
    end

    xref = data.bytesize
    data << "xref\n0 #{objects.size + 1}\n0000000000 65535 f \n".b
    offsets.each { |offset| data << format("%010d 00000 n \n", offset).b }
    data << "trailer\n<< /Size #{objects.size + 1} /Root 1 0 R #{trailer} >>\nstartxref\n#{xref}\n%%EOF\n".b

    path = File.join(Dir.mktmpdir, "raw.pdf")
    File.binwrite(path, data)
    path
  end

  def self.stream(content, dictionary = "")
    deflated = Zlib::Deflate.deflate(content)
    "<< #{dictionary} /Length #{deflated.bytesize} /Filter /FlateDecode >>\nstream\n".b + deflated + "\nendstream".b
  end

  def self.page_drawing(content, resources: "", forms: [])
    [
      "<< /Type /Catalog /Pages 2 0 R >>",
      "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
      "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 600] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> #{resources} >> >>",
      stream(content),
      "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
      *forms
    ]
  end
end

module PdfBuilderHelpers
  def build_pdf(name: "book.pdf", **options)
    PdfBuilder.new(**options).write(name: name)
  end

  def prose(sentences, from: 0)
    PdfBuilder.prose(sentences, from: from)
  end

  def scanned_pdf(pages: 4, text_pages: 0)
    picture = Vips::Image.black(64, 64).cast(:uchar).write_to_buffer(".png")
    document = Prawn::Document.new(page_size: "A5", margin: 50)

    pages.times do |index|
      document.start_new_page unless index.zero?
      document.image(StringIO.new(picture), width: 100)
      document.text(prose(8, from: index)) if index < text_pages
    end

    path = File.join(Dir.mktmpdir, "scan.pdf")
    document.render_file(path)
    path
  end

  def damaged_pdf
    data = File.binread(build_pdf)
    path = File.join(Dir.mktmpdir, "damaged.pdf")
    File.binwrite(path, data.byteslice(0, data.bytesize / 3))
    path
  end

  def nested_forms_pdf(levels: 40)
    forms = Array.new(levels) do |level|
      inner = level + 1 < levels ? "/Next Do /Next Do" : "0 0 m"
      resources = level + 1 < levels ? "/XObject << /Next #{7 + level} 0 R >>" : ""
      RawPdf.stream(inner, "/Type /XObject /Subtype /Form /BBox [0 0 100 100] /Resources << #{resources} >>")
    end

    RawPdf.write(RawPdf.page_drawing("/Top Do", resources: "/XObject << /Top 6 0 R >>", forms: forms))
  end

  def uploaded_pdf(path, name: File.basename(path))
    Rack::Test::UploadedFile.new(path, "application/pdf", original_filename: name)
  end

  def limit_pdf(**changes)
    stub_const("Pdf::Extraction::LIMITS", Pdf::Extraction::LIMITS.merge(changes))
  end
end

RSpec.configure do |config|
  config.include PdfBuilderHelpers
end

module PeterPanPdf
  def self.chapters
    @chapters ||= Epub::Reader.read(Rails.root.join("spec/fixtures/files/gutenberg-16-peter-pan.epub").to_s).entries
      .select { |entry| entry.title.start_with?("Chapter ") }
  end

  def self.paragraphs(chapter)
    chapter.text.split("\n\n").drop(1).map { |paragraph| paragraph.tr("\n", " ") }
  end

  def self.options(**extra)
    sections = chapters.map { |chapter| { title: chapter.title, paragraphs: paragraphs(chapter) } }

    { chapters: sections, header: "Peter Pan", page_numbers: true, info: { Title: "Peter Pan", Author: "J. M. Barrie" } }.merge(extra)
  end
end
