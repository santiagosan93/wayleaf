require "rails_helper"

RSpec.describe Pdf::Reader, "on Peter Pan made into a book-length PDF" do
  def paragraphs(text)
    text.split("\n\n").map { |paragraph| paragraph.squish.delete("-") }.reject(&:empty?)
  end

  def expect_the_seventeen_chapters(**options)
    book = described_class.read(build_pdf(**PeterPanPdf.options(**options)))
    chapters = PeterPanPdf.chapters

    expect(chapters.size).to eq(17)
    expect(book).to have_attributes(title: "Peter Pan", author: "J. M. Barrie")
    expect(book.entries.map(&:title)).to eq(chapters.map(&:title))

    book.entries.zip(chapters) do |entry, chapter|
      expect(paragraphs(entry.text)).to eq(paragraphs(chapter.text)), "#{chapter.title} differs from the EPUB"
    end
  end

  it "gets the titles and every paragraph from the bookmarks" do
    expect_the_seventeen_chapters(bookmarks: true)
  end

  it "gets the same from the headings when there are no bookmarks, with chapters starting mid-page" do
    expect_the_seventeen_chapters(new_pages: false)
  end
end
