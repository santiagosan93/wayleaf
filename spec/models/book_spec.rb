require "rails_helper"

RSpec.describe Book do
  let(:uploader) { create_grown_up }

  describe "catalog membership" do
    it "is in the catalog when it has a Gutenberg id" do
      expect(create_book(uploader: uploader, gutenberg_id: 16)).to be_in_catalog
      expect(create_book(uploader: uploader, title: "Private")).not_to be_in_catalog
    end

    it "is in the catalog when it is public, and several public books can exist" do
      one = create_book(uploader: uploader, title: "One", public: true)
      two = create_book(uploader: uploader, title: "Two", public: true)
      gutenberg = create_book(uploader: uploader, gutenberg_id: 16)
      create_book(uploader: uploader, title: "Private")

      expect([ one, two ]).to all(be_in_catalog)
      expect(described_class.catalog).to contain_exactly(one, two, gutenberg)
    end

    it "keeps a public book nobody holds" do
      book = create_book(uploader: uploader, public: true)

      book.discard_if_unused!

      expect(described_class.exists?(book.id)).to be(true)
    end

    it "stores each Gutenberg book once" do
      create_book(uploader: uploader, gutenberg_id: 16)

      duplicate = described_class.new(title: "Peter Pan again", gutenberg_id: 16, uploader: uploader)

      expect(duplicate).not_to be_valid
      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows any number of books without a Gutenberg id" do
      create_book(uploader: uploader, title: "One")

      expect { create_book(uploader: uploader, title: "Two") }.not_to raise_error
    end
  end

  describe ".search" do
    before do
      create_book(uploader: uploader, title: "Peter Pan", author: "J. M. Barrie", gutenberg_id: 16)
      create_book(uploader: uploader, title: "The Wonderful Wizard of Oz", author: "L. Frank Baum", gutenberg_id: 55)
    end

    it "matches the title or the author, ignoring case" do
      expect(described_class.search("peter").pluck(:title)).to eq([ "Peter Pan" ])
      expect(described_class.search("BAUM").pluck(:title)).to eq([ "The Wonderful Wizard of Oz" ])
    end

    it "treats percent signs and underscores as plain characters" do
      expect(described_class.search("%")).to be_empty
      expect(described_class.search("p_ter")).to be_empty
    end
  end

  describe ".classics" do
    it "lists approved catalog classics in the registry's order and nothing else" do
      create_book(uploader: uploader, title: "Oz", gutenberg_id: 55)
      create_book(uploader: uploader, title: "Peter Pan", gutenberg_id: 16)
      create_book(uploader: uploader, title: "Unapproved Alice", gutenberg_id: 11, approved: false)
      create_book(uploader: uploader, title: "Obscure", gutenberg_id: 999_999)
      create_book(uploader: uploader, title: "Private")

      expect(described_class.classics.map(&:title)).to eq([ "Peter Pan", "Oz" ])
    end
  end

  describe "#approve_chapters!" do
    let(:book) { create_book(uploader: uploader, approved: false, chapter_titles: [ "One", "Two", "Three", "Four" ]) }

    def ids_of(*titles)
      book.chapters.where(title: titles).pluck(:id)
    end

    it "removes the named chapters, renumbers the rest from 1 in order and approves the book" do
      expect(book.approve_chapters!(removing: ids_of("One", "Three"))).to eq(:approved)

      expect(book.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }).to eq([ [ 1, "Two" ], [ 2, "Four" ] ])
      expect(book).to be_chapters_approved
    end

    it "keeps every chapter when nothing is named" do
      book.approve_chapters!

      expect(book.chapters.reload.map(&:position)).to eq([ 1, 2, 3, 4 ])
      expect(book).to be_chapters_approved
    end

    it "refuses when every chapter is named, changing nothing" do
      expect(book.approve_chapters!(removing: book.chapters.pluck(:id))).to eq(:nothing_left)

      expect(book.chapters.reload.map(&:position)).to eq([ 1, 2, 3, 4 ])
      expect(book.reload).not_to be_chapters_approved
    end

    it "ignores ids that belong to another book or to no chapter" do
      other = create_book(uploader: uploader, title: "Other", approved: false, chapter_titles: [ "Elsewhere" ])

      book.approve_chapters!(removing: other.chapters.pluck(:id) + [ 0, "junk" ] + ids_of("Two"))

      expect(other.chapters.reload.count).to eq(1)
      expect(book.chapters.reload.map(&:title)).to eq([ "One", "Three", "Four" ])
    end

    it "deletes nothing when a stale copy approves a book another copy already approved" do
      stale = Book.find(book.id)
      first = ids_of("One", "Two")
      second = ids_of("Three")

      expect(book.approve_chapters!(removing: first)).to eq(:approved)
      expect(stale.approve_chapters!(removing: second, shown: book.chapters.reload.pluck(:id) + first)).to eq(:approved_by_someone_else)

      expect(book.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }).to eq([ [ 1, "Three" ], [ 2, "Four" ] ])
    end

    context "when the book is already approved" do
      let(:shown) { book.chapters.pluck(:id) }
      let(:removing) { ids_of("One", "Four") }

      before { book.approve_chapters!(removing: removing) }

      it "says it was already approved when the shown list minus the removals is the saved list" do
        stale = Book.find(book.id)

        expect(stale.approve_chapters!(removing: removing, shown: shown + removing)).to eq(:already_approved)
      end

      it "compares ids as strings and ignores order and repeats" do
        stale = Book.find(book.id)
        ids = (shown + removing).reverse.map(&:to_s) + shown.map(&:to_s)

        expect(stale.approve_chapters!(removing: removing.map(&:to_s), shown: ids)).to eq(:already_approved)
      end

      it "says someone else approved it when the removals differ from the saved list" do
        expect(book.approve_chapters!(removing: ids_of("Two"), shown: shown + removing)).to eq(:approved_by_someone_else)
      end

      it "says someone else approved it when no shown ids were sent" do
        expect(book.approve_chapters!(removing: removing)).to eq(:approved_by_someone_else)
      end
    end

    it "rolls back the removals when approving fails" do
      allow(book).to receive(:update!).and_raise(ActiveRecord::RecordInvalid)

      expect { book.approve_chapters!(removing: ids_of("One")) }.to raise_error(ActiveRecord::RecordInvalid)

      expect(book.chapters.reload.count).to eq(4)
    end
  end
end
