require "rails_helper"

RSpec.describe GrownUpBook do
  it "lets a grown-up hold a book only once" do
    grown_up = create_grown_up
    book = create_book(uploader: grown_up)
    grown_up.grown_up_books.create!(book: book)

    duplicate = grown_up.grown_up_books.build(book: book)

    expect(duplicate).not_to be_valid
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  describe "#remove!" do
    include ActiveJob::TestHelper

    let(:alex) { create_grown_up }
    let(:sam) { create_grown_up(name: "Sam Lee", email: "sam@example.com") }

    def attach_files(book)
      book.cover.attach(io: StringIO.new(Vips::Image.black(4, 6).pngsave_buffer), filename: "cover.png", content_type: "image/png")
      book.source_file.attach(io: StringIO.new("epub bytes"), filename: "book.epub", content_type: "application/epub+zip")
    end

    it "keeps a catalog book, its chapters and its files, and removes the grown-up book and its groups" do
      book = create_book(uploader: alex, gutenberg_id: 16)
      attach_files(book)
      shelf = alex.shelve!(book)
      shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5")

      expect { shelf.remove! }.to change(GrownUpBook, :count).by(-1).and change(ReadingGroup, :count).by(-1)

      expect(Book.exists?(book.id)).to be(true)
      expect(book.chapters.count).to eq(2)
      expect(book.cover).to be_attached
      expect(book.source_file).to be_attached
    end

    it "keeps another grown-up's entry and groups when one of two holders of a catalog book leaves" do
      book = create_book(uploader: alex, gutenberg_id: 16)
      sam.shelve!(book).reading_groups.create!(name: "Saturdays with Leo", age_range: "8_10")

      alex.shelve!(book).remove!

      expect(sam.grown_up_books.count).to eq(1)
      expect(ReadingGroup.count).to eq(1)
    end

    it "deletes an uploaded book with its chapters, groups, cover and source file" do
      book = create_book(uploader: alex, title: "Private tale")
      attach_files(book)
      blob_keys = [ book.cover.blob.key, book.source_file.blob.key ]
      shelf = alex.shelve!(book)
      shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5")

      perform_enqueued_jobs { shelf.remove! }

      expect(Book.exists?(book.id)).to be(false)
      expect(Chapter.where(book_id: book.id)).to be_empty
      expect(ReadingGroup.count).to eq(0)
      expect(ActiveStorage::Attachment.count).to eq(0)
      expect(ActiveStorage::Blob.count).to eq(0)
      blob_keys.each { |key| expect(ActiveStorage::Blob.service.exist?(key)).to be(false) }
    end
  end
end
