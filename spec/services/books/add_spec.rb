require "rails_helper"

RSpec.describe Books::Add do
  let(:first_grown_up) { create_grown_up }
  let(:second_grown_up) { create_grown_up(name: "Sam Lee", email: "sam@example.com") }

  def add(grown_up, path)
    described_class.call(grown_up: grown_up, file: uploaded_epub(path))
  end

  it "stores a new book with its chapters, cover and source file for the uploader" do
    grown_up_book = add(first_grown_up, build_epub(cover: true))

    book = grown_up_book.book
    expect(book.uploader).to eq(first_grown_up)
    expect(book.chapters.map(&:title)).to eq([ "The Beginning", "The Middle", "The End" ])
    expect(book.chapters.map(&:position)).to eq([ 1, 2, 3 ])
    expect(book.cover).to be_attached
    expect(book.source_file).to be_attached
    expect(book).not_to be_chapters_approved
    expect(first_grown_up.books).to contain_exactly(book)
  end

  it "keeps a Gutenberg book in the catalog" do
    book = add(first_grown_up, peter_pan_fixture).book

    expect(book).to be_in_catalog
    expect(book.gutenberg_id).to eq(16)
  end

  it "reuses the stored book when a Gutenberg book is already in the catalog" do
    stored = add(first_grown_up, peter_pan_fixture).book
    stored.approve_chapters!

    books_before = Book.count
    chapters_before = Chapter.count
    reused = add(second_grown_up, peter_pan_fixture)

    expect(Book.count).to eq(books_before)
    expect(Chapter.count).to eq(chapters_before)
    expect(reused.book).to eq(stored)
    expect(second_grown_up.books).to contain_exactly(stored)
  end

  it "adds a Gutenberg book to the same grown-up's library only once" do
    add(first_grown_up, peter_pan_fixture)

    expect { add(first_grown_up, peter_pan_fixture) }.not_to change(GrownUpBook, :count)
  end

  it "keeps an upload without a Gutenberg identifier private, even when uploaded twice" do
    first = add(first_grown_up, build_epub(title: "Tiny Tale")).book
    second = add(second_grown_up, build_epub(title: "Tiny Tale")).book

    expect(second).not_to eq(first)
    expect(first).not_to be_in_catalog
    expect(first_grown_up.books).to contain_exactly(first)
    expect(second_grown_up.books).to contain_exactly(second)
  end

  it "keeps a Standard Ebooks style upload private even though its source cites Gutenberg" do
    book = add(first_grown_up, build_epub(identifier: "https://standardebooks.org/ebooks/x/y", source: "https://www.gutenberg.org/ebooks/26654")).book

    expect(book).not_to be_in_catalog
  end

  it "stores nothing when the file is refused" do
    expect { add(first_grown_up, build_epub(toc: :ncx, extra_files: { "OEBPS/toc.ncx" => "<ncx><navMap/></ncx>" })) }
      .to raise_error(Epub::Unreadable)

    expect(Book.count).to eq(0)
    expect(GrownUpBook.count).to eq(0)
  end
end
