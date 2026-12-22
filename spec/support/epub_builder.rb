require "zip"
require "tmpdir"

class EpubBuilder
  TINY_PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==")
  DEFAULT_CHAPTERS = [
    { title: "The Beginning", body: "It was a quiet morning.\n\nNobody expected anything." },
    { title: "The Middle", body: "Then a door opened." },
    { title: "The End", body: "And so they went home." }
  ].freeze

  def initialize(title: "Tiny Tale", author: "A. Writer", identifier: "urn:uuid:0000", source: nil, chapters: DEFAULT_CHAPTERS,
                 toc: :nav, single_file: false, cover: false, encryption: nil, extra_files: {}, front_matter: [])
    @title = title
    @author = author
    @identifier = identifier
    @source = source
    @chapters = chapters
    @toc = toc
    @single_file = single_file
    @cover = cover
    @encryption = encryption
    @extra_files = extra_files
    @front_matter = front_matter
  end

  def write(directory = Dir.mktmpdir)
    path = File.join(directory, "book.epub")

    Zip::OutputStream.open(path) do |zip|
      files.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    end

    path
  end

  private

    def files
      list = {
        "mimetype" => "application/epub+zip",
        "META-INF/container.xml" => container_xml,
        "OEBPS/content.opf" => package_xml,
        "OEBPS/#{@toc == :nav ? 'toc.xhtml' : 'toc.ncx'}" => (@toc == :nav ? nav_xml : ncx_xml)
      }
      list["META-INF/encryption.xml"] = @encryption if @encryption
      list["OEBPS/cover.png"] = TINY_PNG if @cover
      documents.each { |name, html| list["OEBPS/#{name}"] = html }
      list.merge(@extra_files)
    end

    def sections
      @front_matter.map { |entry| entry.merge(front: true) } + @chapters
    end

    def documents
      return { "book.xhtml" => xhtml("All", sections.each_with_index.map { |entry, index| section_html(entry, "s#{index}") }.join) } if @single_file

      sections.each_with_index.to_h do |entry, index|
        [ "part-#{index}.xhtml", xhtml(entry[:title], section_html(entry, "s#{index}")) ]
      end
    end

    def section_html(entry, id)
      paragraphs = entry[:body].to_s.split("\n\n").map { |paragraph| "<p>#{paragraph}</p>" }.join
      %(<section id="#{id}"><h2>#{entry[:title]}</h2>#{paragraphs}</section>)
    end

    def xhtml(title, body)
      %(<?xml version="1.0" encoding="utf-8"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>#{title}</title></head><body>#{body}</body></html>)
    end

    def target(index)
      @single_file ? "book.xhtml#s#{index}" : "part-#{index}.xhtml"
    end

    def container_xml
      %(<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>)
    end

    def package_xml
      items = documents.keys.each_with_index.map { |name, index| %(<item id="d#{index}" href="#{name}" media-type="application/xhtml+xml"/>) }
      items << (@toc == :nav ? %(<item id="toc" href="toc.xhtml" media-type="application/xhtml+xml" properties="nav"/>) : %(<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>))
      items << %(<item id="cover" href="cover.png" media-type="image/png" properties="cover-image"/>) if @cover
      refs = documents.keys.each_index.map { |index| %(<itemref idref="d#{index}"/>) }
      source = @source ? "<dc:source>#{@source}</dc:source>" : ""
      author = @author ? "<dc:creator>#{@author}</dc:creator>" : ""
      spine_toc = @toc == :ncx ? %( toc="ncx") : ""
      %(<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">#{@identifier}</dc:identifier><dc:title>#{@title}</dc:title>#{author}#{source}</metadata><manifest>#{items.join}</manifest><spine#{spine_toc}>#{refs.join}</spine></package>)
    end

    def nav_xml
      links = sections.each_with_index.map { |entry, index| %(<li><a href="#{target(index)}">#{entry[:title]}</a></li>) }.join
      %(<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>#{links}</ol></nav></body></html>)
    end

    def ncx_xml
      points = sections.each_with_index.map do |entry, index|
        %(<navPoint id="n#{index}" playOrder="#{index + 1}"><navLabel><text>#{entry[:title]}</text></navLabel><content src="#{target(index)}"/></navPoint>)
      end

      %(<?xml version="1.0"?><ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1"><navMap>#{points.join}</navMap></ncx>)
    end
end

module EpubHelpers
  def build_epub(**options)
    EpubBuilder.new(**options).write
  end

  def peter_pan_fixture
    file_fixture("gutenberg-16-peter-pan.epub").to_s
  end

  def uploaded_epub(path, content_type: "application/epub+zip")
    Rack::Test::UploadedFile.new(path, content_type)
  end
end

RSpec.configure do |config|
  config.include EpubHelpers
end
