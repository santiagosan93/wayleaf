require "rails_helper"

RSpec.describe Epub::Reader do
  def read(path)
    described_class.read(path)
  end

  def utf16(xml)
    xml.encode("UTF-16")
  end

  describe "a Project Gutenberg EPUB" do
    subject(:book) { read(peter_pan_fixture) }

    it "reads the title, author and Gutenberg id" do
      expect(book.title).to eq("Peter Pan")
      expect(book.author).to eq("J. M. Barrie")
      expect(book.gutenberg_id).to eq(16)
    end

    it "reads the cover from inside the file" do
      expect(book.cover.content_type).to eq("image/jpeg")
      expect(book.cover.bytes.byteslice(0, 2).bytes).to eq([ 0xFF, 0xD8 ])
    end

    it "keeps every table of contents entry in order, with the 17 real chapters among the extras" do
      titles = book.entries.map(&:title)

      expect(titles.first(3)).to eq([ "Peter Pan", "[PETER AND WENDY]", "Contents" ])
      expect(titles.grep(/\AChapter /).size).to eq(17)
      expect(titles.last).to match(/PROJECT GUTENBERG.+LICENSE/)
      expect(book.entries.size).to eq(21)
    end

    it "cuts each chapter's text between its own heading and the next entry" do
      first = book.entries.find { |entry| entry.title.start_with?("Chapter I.") }

      expect(first.text).to start_with("Chapter I.\nPETER BREAKS THROUGH")
      expect(first.text).to include("All children, except one, grow up.")
      expect(first.text).not_to include("THE SHADOW")
    end

    it "ends the last chapter at the story's last words, not at Project Gutenberg's end matter" do
      chapter = book.entries.find { |entry| entry.title.start_with?("Chapter XVII") }

      expect(chapter.text).to end_with("so long as children are gay and innocent and heartless.\n\nTHE END")
      expect(chapter.text).not_to include("END OF THE PROJECT GUTENBERG")
    end

    it "keeps the licence text in the licence entry" do
      expect(book.entries.last.text).to include("Project Gutenberg")
    end
  end

  describe "the Project Gutenberg end marker" do
    def last_chapter_text(identifier:, marker:)
      chapters = [
        { title: "One", body: "Opening words." },
        { title: "Two", body: "The real last words.\n\n#{marker}\n\nLicence text that should not be kept." }
      ]
      read(build_epub(identifier: identifier, chapters: chapters)).entries.last.text
    end

    it "cuts a Gutenberg book at a mixed-case marker" do
      text = last_chapter_text(identifier: "http://www.gutenberg.org/203", marker: "*** END OF THE PROJECT GUTENBERG eBook MARKER ***")

      expect(text).to end_with("The real last words.")
    end

    it "cuts a Gutenberg book at the older wording" do
      text = last_chapter_text(identifier: "http://www.gutenberg.org/204", marker: "End of the Project Gutenberg EBook of Marker, by Someone")

      expect(text).to end_with("The real last words.")
    end

    it "keeps the text of a book that is not from Gutenberg and quotes the marker" do
      text = last_chapter_text(identifier: "urn:uuid:0000", marker: "*** END OF THE PROJECT GUTENBERG EBOOK ***")

      expect(text).to include("Licence text that should not be kept.")
    end
  end

  describe "chapter lists" do
    it "reads an EPUB3 navigation document" do
      book = read(build_epub(toc: :nav))

      expect(book.entries.map(&:title)).to eq([ "The Beginning", "The Middle", "The End" ])
      expect(book.entries.first.text).to eq("The Beginning\n\nIt was a quiet morning.\n\nNobody expected anything.")
    end

    it "reads an EPUB2 toc.ncx" do
      book = read(build_epub(toc: :ncx))

      expect(book.entries.map(&:title)).to eq([ "The Beginning", "The Middle", "The End" ])
      expect(book.entries.last.text).to include("And so they went home.")
    end

    it "runs a chapter from its anchor to the next entry's anchor when entries share one file" do
      book = read(build_epub(single_file: true))

      expect(book.entries.map(&:title)).to eq([ "The Beginning", "The Middle", "The End" ])
      expect(book.entries[0].text).to include("Nobody expected anything.")
      expect(book.entries[0].text).not_to include("Then a door opened.")
      expect(book.entries[1].text).to eq("The Middle\n\nThen a door opened.")
    end

    it "keeps front matter entries so the grown-up can delete them" do
      book = read(build_epub(front_matter: [ { title: "Contents", body: "Chapter list" } ]))

      expect(book.entries.map(&:title)).to eq([ "Contents", "The Beginning", "The Middle", "The End" ])
    end

    it "refuses an EPUB whose chapter list is absurdly long" do
      stub_const("Epub::Reader::MAX_ENTRIES", 2)

      expect { read(build_epub) }.to raise_error(Epub::Unreadable, /too long/)
    end

    it "refuses an EPUB with no chapter list" do
      path = build_epub(toc: :ncx, extra_files: { "OEBPS/toc.ncx" => %(<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><navMap/></ncx>) })

      expect { read(path) }.to raise_error(Epub::Unreadable, /chapter list/)
    end
  end

  describe "Gutenberg detection" do
    it "uses the package identifier" do
      expect(read(build_epub(identifier: "http://www.gutenberg.org/16")).gutenberg_id).to eq(16)
      expect(read(build_epub(identifier: "https://www.gutenberg.org/55")).gutenberg_id).to eq(55)
    end

    it "ignores a Gutenberg link in the source, as Standard Ebooks books have" do
      book = read(build_epub(identifier: "https://standardebooks.org/ebooks/j-m-barrie/peter-and-wendy", source: "https://www.gutenberg.org/ebooks/26654"))

      expect(book.gutenberg_id).to be_nil
    end

    it "ignores identifiers that only look like Gutenberg" do
      expect(read(build_epub(identifier: "http://www.gutenberg.org.evil.example/16")).gutenberg_id).to be_nil
      expect(read(build_epub(identifier: "http://www.gutenberg.org/ebooks/search")).gutenberg_id).to be_nil
      expect(read(build_epub(identifier: "http://www.gutenberg.org/99999999999999")).gutenberg_id).to be_nil
    end
  end

  describe "covers" do
    it "returns no cover for an SVG sent as a PNG" do
      svg = %(<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg>)

      expect(read(build_epub(cover: true, extra_files: { "OEBPS/cover.png" => svg })).cover).to be_nil
    end

    it "returns no cover for bytes that are not an image" do
      expect(read(build_epub(cover: true, extra_files: { "OEBPS/cover.png" => "not an image " * 50 })).cover).to be_nil
    end

    it "returns the cover bytes and type" do
      cover = read(build_epub(cover: true)).cover

      expect(cover.content_type).to eq("image/png")
      expect(cover.bytes).to eq(EpubBuilder::TINY_PNG)
    end

    it "returns no cover for a truncated GIF that claims huge dimensions" do
      gif = "GIF89a".b + [ 30_000, 30_000, 0xF0, 0, 0 ].pack("vvCCC") + "\x00\x00\x00\xFF\xFF\xFF".b + ",".b + [ 0, 0, 30_000, 30_000, 0 ].pack("vvvvC")

      expect(read(build_epub(cover: true, extra_files: { "OEBPS/cover.png" => gif })).cover).to be_nil
    end

    it "returns no cover when its pixel count is over the cap" do
      stub_const("Epub::Package::MAX_COVER_PIXELS", 0)

      expect(read(build_epub(cover: true)).cover).to be_nil
    end

    it "returns no cover when a thumbnail cannot be decoded" do
      allow(Vips::Image).to receive(:thumbnail_buffer).and_raise(Vips::Error, "bad image")

      expect(read(build_epub(cover: true)).cover).to be_nil
    end

    it "returns no cover when the file has none" do
      expect(read(build_epub).cover).to be_nil
    end
  end

  describe "metadata length" do
    let(:long) { "word " * 400 }

    let(:book) do
      read(build_epub(title: long, author: long, chapters: [ { title: long, body: "Text." } ]))
    end

    it "squishes and caps the title, author, and chapter titles" do
      expect(book.title.length).to be <= 200
      expect(book.author.length).to be <= 200
      expect(book.entries.first.title.length).to be <= 200
      expect(book.title).to start_with("word word")
    end

    it "squishes whitespace in a short title" do
      expect(read(build_epub(title: "  Tiny \n  Tale ")).title).to eq("Tiny Tale")
    end
  end

  describe "DRM" do
    let(:locked) do
      %(<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container" xmlns:enc="http://www.w3.org/2001/04/xmlenc#"><enc:EncryptedData><enc:EncryptionMethod Algorithm="http://www.w3.org/2001/04/xmlenc#aes128-cbc"/><enc:CipherData><enc:CipherReference URI="OEBPS/part-0.xhtml"/></enc:CipherData></enc:EncryptedData></encryption>)
    end

    it "refuses a file whose content is encrypted, naming where DRM-free books are" do
      expect { read(build_epub(encryption: locked)) }.to raise_error(Epub::DrmLocked, /Standard Ebooks.*Project Gutenberg/m)
    end

    it "allows font obfuscation, which is not DRM" do
      obfuscated = %w[ http://www.idpf.org/2008/embedding http://ns.adobe.com/pdf/enc#RC ].map do |algorithm|
        %(<enc:EncryptedData><enc:EncryptionMethod Algorithm="#{algorithm}"/><enc:CipherData><enc:CipherReference URI="OEBPS/font.otf"/></enc:CipherData></enc:EncryptedData>)
      end.join
      encryption = %(<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container" xmlns:enc="http://www.w3.org/2001/04/xmlenc#">#{obfuscated}</encryption>)

      expect(read(build_epub(encryption: encryption)).entries.size).to eq(3)
    end

    it "refuses a file that mixes obfuscated fonts with encrypted text" do
      mixed = locked.sub("<enc:EncryptedData>", %(<enc:EncryptedData><enc:EncryptionMethod Algorithm="http://www.idpf.org/2008/embedding"/></enc:EncryptedData><enc:EncryptedData>))

      expect { read(build_epub(encryption: mixed)) }.to raise_error(Epub::DrmLocked)
    end
  end

  describe "hostile input" do
    it "refuses a file that is not a zip" do
      path = File.join(Dir.mktmpdir, "book.epub")
      File.write(path, "just some text")

      expect { read(path) }.to raise_error(Epub::Unreadable, /valid EPUB/)
    end

    it "refuses a zip with a path that climbs out of the archive" do
      path = build_epub(extra_files: { "../../evil.txt" => "x" })

      expect { read(path) }.to raise_error(Epub::Unreadable, /unsafe/)
    end

    it "refuses an archive with too many files" do
      stub_const("Epub::Archive::MAX_ENTRIES", 3)

      expect { read(build_epub) }.to raise_error(Epub::Unreadable, /too many files/)
    end

    it "refuses an archive that unpacks to too much" do
      stub_const("Epub::Archive::MAX_TOTAL_BYTES", 500)

      expect { read(build_epub) }.to raise_error(Epub::Unreadable, /too large/)
    end

    it "refuses a single file that unpacks to too much" do
      stub_const("Epub::Archive::MAX_ENTRY_BYTES", 100)

      expect { read(build_epub) }.to raise_error(Epub::Unreadable, /too large/)
    end

    it "does not resolve external entities in package files" do
      secret = File.join(Dir.mktmpdir, "secret.txt")
      File.write(secret, "TOP-SECRET-VALUE")
      container = %(<?xml version="1.0"?><!DOCTYPE c [<!ENTITY x SYSTEM "file://#{secret}">]><container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf">&x;</rootfile></rootfiles></container>)

      expect { read(build_epub(extra_files: { "META-INF/container.xml" => container })) }.to raise_error(Epub::Unreadable)
    end

    it "does not resolve external entities in chapter text" do
      secret = File.join(Dir.mktmpdir, "secret.txt")
      File.write(secret, "TOP-SECRET-VALUE")
      html = %(<?xml version="1.0"?><!DOCTYPE html [<!ENTITY x SYSTEM "file://#{secret}">]><html xmlns="http://www.w3.org/1999/xhtml"><body><section id="s0"><h2>The Beginning</h2><p>&x;</p></section></body></html>)

      book = read(build_epub(extra_files: { "OEBPS/part-0.xhtml" => html }))

      expect(book.entries.map(&:text).join).not_to include("TOP-SECRET-VALUE")
    end

    it "refuses a billion-laughs DTD hidden in UTF-16 instead of crashing" do
      laughs = %(<!DOCTYPE l [<!ENTITY a "aaaaaaaaaa"><!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;"><!ENTITY c "&b;&b;&b;&b;&b;&b;&b;&b;&b;&b;"><!ENTITY d "&c;&c;&c;&c;&c;&c;&c;&c;&c;&c;">]>)
      package = utf16(%(<?xml version="1.0" encoding="UTF-16"?>#{laughs}<package><metadata><title>&d;</title></metadata></package>))

      expect { read(build_epub(extra_files: { "OEBPS/content.opf" => package })) }.to raise_error(Epub::Unreadable, /features/)
    end

    describe "external entities in UTF-16 package files" do
      let(:doctype) { %(<!DOCTYPE x [<!ENTITY xxe SYSTEM "file:///etc/passwd">]>) }

      it "refuses them in container.xml" do
        container = utf16(%(<?xml version="1.0" encoding="UTF-16"?>#{doctype}<container><rootfiles><rootfile full-path="OEBPS/content.opf">&xxe;</rootfile></rootfiles></container>))

        expect { read(build_epub(extra_files: { "META-INF/container.xml" => container })) }.to raise_error(Epub::Unreadable, /features/)
      end

      it "refuses them in the package file" do
        package = utf16(%(<?xml version="1.0" encoding="UTF-16"?>#{doctype}<package><metadata><title>&xxe;</title></metadata></package>))

        expect { read(build_epub(extra_files: { "OEBPS/content.opf" => package })) }.to raise_error(Epub::Unreadable, /features/)
      end

      it "refuses them in the chapter list" do
        ncx = utf16(%(<?xml version="1.0" encoding="UTF-16"?>#{doctype}<ncx><navMap><navPoint><navLabel><text>&xxe;</text></navLabel><content src="x.xhtml"/></navPoint></navMap></ncx>))

        expect { read(build_epub(toc: :ncx, extra_files: { "OEBPS/toc.ncx" => ncx })) }.to raise_error(Epub::Unreadable, /features/)
      end
    end

    it "keeps accepting a plain DOCTYPE that only names a public DTD" do
      ncx = %(<?xml version="1.0"?><!DOCTYPE ncx PUBLIC "-//NISO//DTD ncx 2005-1//EN" "http://www.daisy.org/z3986/2005/ncx-2005-1.dtd"><ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><navMap><navPoint id="n0"><navLabel><text>The Beginning</text></navLabel><content src="part-0.xhtml"/></navPoint></navMap></ncx>)

      expect(read(build_epub(toc: :ncx, extra_files: { "OEBPS/toc.ncx" => ncx })).entries.map(&:title)).to eq([ "The Beginning" ])
    end

    it "refuses a package file that is not XML at all" do
      expect { read(build_epub(extra_files: { "OEBPS/content.opf" => "\x00\x01 not xml <<<" })) }.to raise_error(Epub::Unreadable, /valid EPUB/)
    end

    it "treats an encryption file that cannot be read as DRM" do
      expect { read(build_epub(encryption: "\x00\x01 not xml at all <<<")) }.to raise_error(Epub::DrmLocked)
    end

    it "refuses a chapter file bigger than the per-file limit" do
      stub_const("Epub::Reader::MAX_SPINE_FILE_BYTES", 200)

      expect { read(build_epub(chapters: [ { title: "Long", body: "word " * 100 } ])) }.to raise_error(Epub::Unreadable, /too large/)
    end

    it "refuses a book whose chapters hold too much text in total" do
      stub_const("Epub::Reader::MAX_TEXT_CHARS", 30)

      expect { read(build_epub) }.to raise_error(Epub::Unreadable, /too much text/)
    end

    it "refuses a book whose markup is large even when it holds almost no text" do
      stub_const("Epub::Archive::MAX_MARKUP_BYTES", 5_000)
      chapters = Array.new(3) { |index| { title: "Empty #{index}", body: "<i></i>" * 400 } }

      expect { read(build_epub(chapters: chapters)) }.to raise_error(Epub::Unreadable, /too large/)
    end

    it "does not count a cover image toward the markup limit" do
      stub_const("Epub::Archive::MAX_MARKUP_BYTES", 5_000)

      expect(read(build_epub(cover: true)).cover).to be_present
    end

    describe "an unexpected failure while reading" do
      before { allow(Rails.logger).to receive(:error) }

      it "refuses with the generic message and logs the failure when the HTML parser raises" do
        allow(Nokogiri).to receive(:HTML5).and_raise(ArgumentError, "Document tree depth limit exceeded")

        expect { read(build_epub) }.to raise_error(Epub::Unreadable, "Wayleaf couldn't read this EPUB.")
        expect(Rails.logger).to have_received(:error).with(/ArgumentError: Document tree depth limit exceeded/)
      end

      it "refuses with the generic message when the stack overflows" do
        allow(Nokogiri).to receive(:HTML5).and_raise(SystemStackError)

        expect { read(build_epub) }.to raise_error(Epub::Unreadable, "Wayleaf couldn't read this EPUB.")
      end

      it "keeps the specific message of a refusal the reader raised itself" do
        expect { read(build_epub(encryption: "\x00\x01 not xml at all <<<")) }.to raise_error(Epub::DrmLocked)
      end

      it "refuses a chapter nested thousands of levels deep" do
        deep = [ { title: "Deep", body: "<div>" * 5_000 + "deep" + "</div>" * 5_000 } ]

        expect { read(build_epub(chapters: deep)) }.to raise_error(Epub::Unreadable, "Wayleaf couldn't read this EPUB.")
      end

      it "refuses an element with a thousand attributes" do
        attributes = Array.new(1_000) { |index| %(a#{index}="1") }.join(" ")

        expect { read(build_epub(chapters: [ { title: "Attrs", body: "</p><p #{attributes}>attrs" } ])) }.to raise_error(Epub::Unreadable, "Wayleaf couldn't read this EPUB.")
      end
    end

    it "stores chapter text as plain text, never markup" do
      chapters = [ { title: "Tricky", body: %(<b>bold</b> <script>alert(1)</script> &lt;img src=x onerror=alert(2)&gt;) } ]

      text = read(build_epub(chapters: chapters)).entries.first.text

      expect(text).to include("bold")
      expect(text).not_to include("<b>")
      expect(text).not_to include("alert(1)")
      expect(text).to include("<img src=x onerror=alert(2)>")
    end
  end
end
