require "rails_helper"

RSpec.describe "Adding a book from a PDF" do
  def upload(path, name: File.basename(path), **extra)
    post books_path, params: { book_file: uploaded_pdf(path, name: name), **extra }
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def refusal(reason)
    Pdf::Unreadable::REASONS.fetch(reason)
  end

  def expect_refused(path, message)
    expect { upload path }.not_to change(Book, :count)

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to eq(message)
    expect(ActiveStorage::Blob.count).to eq(0)

    follow_redirect!

    expect(response).to have_http_status(:ok)
  end

  let(:title_page) { [ { title: "Tiny Tale", paragraphs: [ prose(8) ] } ] }

  before { sign_in_as("Alex Rivera", "alex@example.com") }

  it "shows the chapter list, then approves it and keeps the book private with the original file" do
    path = build_pdf(front: title_page, bookmarks: true, padding: 20)

    upload path
    book = Book.find_by!(title: "Tiny Tale")

    expect(response).to redirect_to(book_chapters_path(book))
    expect(book).to have_attributes(author: "A. Writer", gutenberg_id: nil)
    expect(book).not_to be_in_catalog
    expect(book.cover).not_to be_attached
    expect(book.source_file.filename.to_s).to eq("tiny-tale.pdf")
    expect(book.source_file.content_type).to eq("application/pdf")
    expect(book.source_file.download).to eq(File.binread(path))

    follow_redirect!

    expect(page.css("li[id^='chapter_'] p.font-medium").map(&:text)).to eq([ "Opening pages", *PdfBuilder::DEFAULT_CHAPTERS.pluck(:title) ])
    opening = page.at_css("#chapter_#{book.chapters.first.id}")
    expect(opening.at_css("input[checked]")).to be_present
    expect(page.css("input[checked]").size).to eq(1)

    post book_chapter_approval_path(book), params: { remove_chapter_ids: [ book.chapters.first.id ], shown_chapter_ids: book.chapters.map(&:id) }

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("Tiny Tale is in your library.")
    expect(book.reload.chapters.map { |chapter| [ chapter.position, chapter.title ] })
      .to eq(PdfBuilder::DEFAULT_CHAPTERS.each.with_index(1).map { |chapter, position| [ position, chapter[:title] ] })

    get root_path

    expect(page.at_css("li [data-cover]").text).to include("Tiny Tale")
    expect(page.css("li [data-cover] img")).to be_empty
  end

  it "keeps a PDF out of another grown-up's search" do
    upload build_pdf(bookmarks: true)
    book = Book.find_by!(title: "Tiny Tale")
    post book_chapter_approval_path(book)

    sign_in_as("Sam Lee", "sam@example.com")
    get new_book_path(q: "Tiny Tale")

    expect(response.body).to include("Nobody has added a book matching")
  end

  it "lets the owner make a PDF public" do
    sign_in_as("Santiago", GrownUp::OWNER_EMAIL)
    upload build_pdf(bookmarks: true), public: "1"
    book = Book.find_by!(title: "Tiny Tale")
    post book_chapter_approval_path(book)

    sign_in_as("Sam Lee", "sam@example.com")
    get new_book_path(q: "Tiny Tale")

    expect(book.reload).to be_in_catalog
    expect(response.body).to include("Add to my library")
  end

  it "reads a PDF that was renamed to .epub, by what is in it" do
    upload build_pdf(bookmarks: true), name: "book.epub"

    expect(Book.sole.source_file.content_type).to eq("application/pdf")
  end

  it "reads an EPUB that was renamed to .pdf, by what is in it" do
    upload build_epub(title: "Tiny Tale"), name: "book.pdf"

    expect(Book.sole.source_file.filename.to_s).to eq("tiny-tale.epub")
  end

  it "uses the file's name as the title when the PDF's own is useless" do
    upload build_pdf(info: { Title: "Microsoft Word - draft.doc" }, bookmarks: true), name: "the_secret_garden.pdf"

    expect(Book.sole.title).to eq("The Secret Garden")
  end

  it "refuses a file that is neither an EPUB nor a PDF, whatever its name says" do
    path = File.join(Dir.mktmpdir, "notes.pdf")
    File.write(path, "just some notes")

    expect_refused path, "That file isn't an EPUB or a PDF."
  end

  it "refuses an empty file" do
    path = File.join(Dir.mktmpdir, "empty.pdf")
    File.write(path, "")

    expect_refused path, "That file isn't an EPUB or a PDF."
  end

  it "refuses a password-protected PDF" do
    expect_refused build_pdf(user_password: "secret"), refusal("locked")
  end

  it "refuses a scanned PDF" do
    expect_refused scanned_pdf, refusal("scanned")
  end

  it "refuses a damaged PDF" do
    expect_refused damaged_pdf, refusal("damaged")
  end

  it "refuses a PDF built to take forever" do
    expect_refused nested_forms_pdf, refusal("too_complex")
  end

  it "refuses a PDF with too many pages" do
    limit_pdf(pages: 2)

    expect_refused build_pdf, refusal("too_many_pages")
  end

  it "refuses a PDF with too much text" do
    stub_const("Books::MAX_TEXT_CHARS", 100)

    expect_refused build_pdf, refusal("too_much_text")
  end

  it "refuses a PDF whose chapters can't be found, and suggests the EPUB" do
    expect_refused build_pdf(chapters: [ { title: nil, paragraphs: [ prose(80) ] } ]), refusal("no_chapters")
    expect(refusal("no_chapters")).to include("EPUB")
  end
end
