require "rails_helper"

RSpec.describe "Adding a book from an EPUB" do
  let(:removable) { [ "Peter Pan", "[PETER AND WENDY]", "Contents", "THE FULL PROJECT GUTENBERG™ LICENSE" ] }

  def sign_in_as(name, email)
    mock_google_sign_in(name: name, email: email)
    get "/auth/google_oauth2/callback"
  end

  def upload(path)
    post books_path, params: { epub: uploaded_epub(path) }
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def approve(book, removing: [])
    ids = book.chapters.where(title: removing).pluck(:id)
    post book_chapter_approval_path(book), params: { remove_chapter_ids: ids }
  end

  def approve_peter_pan
    upload peter_pan_fixture
    book = Book.find_by!(gutenberg_id: 16)
    approve book, removing: removable
    book
  end

  before { sign_in_as("Alex Rivera", "alex@example.com") }

  it "shows the chapter list of an uploaded Gutenberg book, then approves it without the extras and shows its cover in the library" do
    upload peter_pan_fixture
    book = Book.find_by!(gutenberg_id: 16)

    expect(response).to redirect_to(book_chapters_path(book))

    follow_redirect!

    expect(response.body).to include("Check the chapters of Peter Pan")
    expect(page.css("li[id^='chapter_']").size).to eq(21)
    chapter_one = page.at_css("#chapter_#{book.chapters.find_by!(position: 4).id}")
    expect(chapter_one.text).to include("Chapter I. PETER BREAKS THROUGH", "All children, except one, grow up.")
    expect(book.chapters.count).to eq(21)

    approve book, removing: removable

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("Peter Pan is in your library.")
    expect(book.chapters.pluck(:position)).to eq((1..17).to_a)
    expect(book.chapters.first.title).to eq("Chapter I. PETER BREAKS THROUGH")

    get root_path

    expect(response.body).to include(%(alt="Cover of Peter Pan"))
  end

  it "keeps a chapter that was ticked for removal and then unticked" do
    upload build_epub(title: "Tiny Tale")
    book = Book.find_by!(title: "Tiny Tale")

    approve book

    expect(book.chapters.count).to eq(3)
  end

  it "leaves the library showing a placeholder cover for a book without one" do
    upload build_epub(title: "Tiny Tale")
    approve Book.find_by!(title: "Tiny Tale")

    get root_path

    cover = page.at_css("li [data-cover]")
    expect(cover.text).to include("Tiny Tale")
    expect(cover.css("img")).to be_empty
  end

  it "lists a book in the library with a link to check its chapters until they are approved" do
    upload build_epub(title: "Tiny Tale")
    book = Book.find_by!(title: "Tiny Tale")

    get root_path

    expect(page.at_css("a[href='#{book_chapters_path(book)}']").text).to eq("Check chapters")

    get book_chapters_path(book)

    expect(response.body).to include("Check the chapters of Tiny Tale")
  end

  it "lets a second grown-up find the Gutenberg book and add it without a chapter check" do
    approve_peter_pan
    upload build_epub(title: "My Private Story", author: "Mia Writer")
    approve Book.find_by!(title: "My Private Story")
    delete sign_out_path

    sign_in_as("Sam Lee", "sam@example.com")
    get new_book_path

    expect(response.body).to include("Well-loved classics", "Peter Pan", "Add to my library")
    expect(response.body).not_to include("My Private Story")

    get new_book_path(q: "barrie")
    post grown_up_books_path(book_id: Book.find_by!(gutenberg_id: 16).id)

    expect(response).to redirect_to(root_path)

    get root_path

    expect(response.body).to include(%(alt="Cover of Peter Pan"))
    expect(response.body).not_to include("Check chapters")
    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(Book.find_by!(gutenberg_id: 16).chapters.count).to eq(17)

    get new_book_path(q: "private story")

    expect(response.body).to include("Nobody has added a book matching")
  end

  it "reuses the stored copy when a second grown-up uploads a Gutenberg book already in the catalog" do
    approve_peter_pan
    delete sign_out_path
    sign_in_as("Sam Lee", "sam@example.com")

    upload peter_pan_fixture

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("Peter Pan is in your library.")
    expect(Book.where(gutenberg_id: 16).count).to eq(1)
  end

  it "keeps books the first grown-up has not approved out of search" do
    upload peter_pan_fixture
    delete sign_out_path
    sign_in_as("Sam Lee", "sam@example.com")

    get new_book_path(q: "peter")

    expect(response.body).to include("Nobody has added a book matching")
  end

  it "keeps another grown-up's chapter check out of reach" do
    upload build_epub(title: "Tiny Tale")
    book = Book.find_by!(title: "Tiny Tale")
    delete sign_out_path
    sign_in_as("Sam Lee", "sam@example.com")

    get book_chapters_path(book)

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("That book is already out of your library.")
  end

  it "refuses a DRM-locked book with a clear message" do
    locked = %(<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container" xmlns:enc="http://www.w3.org/2001/04/xmlenc#"><enc:EncryptedData><enc:EncryptionMethod Algorithm="http://www.w3.org/2001/04/xmlenc#aes128-cbc"/></enc:EncryptedData></encryption>)

    upload build_epub(encryption: locked)

    expect(response).to redirect_to(new_book_path)

    follow_redirect!

    expect(response.body).to include("locked with DRM", "Standard Ebooks", "Project Gutenberg")
    expect(Book.count).to eq(0)
  end

  it "refuses a file that is not an EPUB" do
    path = File.join(Dir.mktmpdir, "notes.epub")
    File.write(path, "plain text")

    upload path

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to eq("This file isn't a valid EPUB.")
    expect(Book.count).to eq(0)
  end

  it "asks for a file when none is chosen" do
    post books_path

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to eq("Choose an EPUB file to upload.")
  end

  it "shows book text as plain text, never as markup" do
    upload build_epub(title: "&lt;i&gt;Bold&lt;/i&gt; Title", chapters: [ { title: "&lt;b&gt;One&lt;/b&gt;", body: "&lt;script&gt;alert(1)&lt;/script&gt;" } ])

    follow_redirect!

    expect(response.body).to include("Check the chapters of &lt;i&gt;Bold&lt;/i&gt; Title")
    expect(page.css("main script")).to be_empty
    expect(page.css("main b, main i")).to be_empty
  end

  it "opens the same book again when one upload form is sent twice, before and after its chapters are approved" do
    get new_book_path
    token = page.at_css("form[enctype] input[name=creation_token]")&.[]("value")
    path = build_epub
    send_form = ->(file = path) { post books_path, params: { epub: uploaded_epub(file), creation_token: token } }

    send_form.call
    book = Book.sole
    send_form.call
    expect(response).to redirect_to(book_chapters_path(book))
    approve book, removing: [ "The End" ]
    send_form.call
    expect(response).to redirect_to(root_path)
    expect(Book.count).to eq(1)

    send_form.call(build_epub(title: "Another Book"))
    expect(Book.count).to eq(2)
  end

  it "adds a second book when the same file is picked on a page opened again" do
    path = build_epub

    2.times do
      get new_book_path
      post books_path, params: { epub: uploaded_epub(path), creation_token: page.at_css("form[enctype] input[name=creation_token]")&.[]("value") }
    end

    expect(Book.count).to eq(2)
  end

  describe "making a book public" do
    let(:path) { build_epub(title: "Family Story") }

    def sign_in_as_owner
      sign_in_as("Santi", GrownUp::OWNER_EMAIL)
    end

    def checkbox
      page.at_css("form[enctype] input[type=checkbox][name=public]")
    end

    def send_form(**ticks)
      post books_path, params: { epub: uploaded_epub(path), creation_token: "from-one-form", **ticks }
    end

    def search_as_sam
      sign_in_as("Sam Lee", "sam@example.com")
      get new_book_path(q: "family story")
    end

    it "offers the owner an unticked checkbox, above the upload button" do
      sign_in_as_owner

      get new_book_path

      expect(checkbox).to be_present
      expect(checkbox["checked"]).to be_nil
      expect(checkbox.ancestors("label").text).to include("Make this book public")
      expect(response.body.index("Make this book public")).to be < response.body.index("Choose an EPUB to upload")
    end

    it "offers no checkbox to anyone else" do
      get new_book_path

      expect(checkbox).to be_nil
      expect(response.body).not_to include("Make this book public")
    end

    it "lets a second grown-up find and add the owner's public book, only once its chapters are approved" do
      sign_in_as_owner
      send_form public: "1"
      book = Book.sole

      search_as_sam
      expect(response.body).to include("Nobody has added a book matching")
      post grown_up_books_path(book_id: book.id)
      expect(flash[:alert]).to eq("That book isn't in Wayleaf's catalog.")

      sign_in_as_owner
      approve book, removing: [ "The End" ]
      search_as_sam
      expect(response.body).to include("Family Story", "Add to my library")
      post grown_up_books_path(book_id: book.id)

      expect(flash[:notice]).to eq("Family Story is in your library.")
    end

    it "keeps the owner's unticked upload private" do
      sign_in_as_owner
      send_form public: "0"
      book = Book.sole
      approve book, removing: [ "The End" ]

      search_as_sam
      expect(response.body).to include("Nobody has added a book matching")
      post grown_up_books_path(book_id: book.id)

      expect(flash[:alert]).to eq("That book isn't in Wayleaf's catalog.")
      expect(book.reload).not_to be_in_catalog
    end

    it "ignores a public param sent by anyone else, on a first send and on a resend" do
      2.times do
        send_form public: "1"

        expect(response).to redirect_to(book_chapters_path(Book.sole))
        expect(Book.sole).not_to be_public
      end
    end

    it "makes the book public, with no second copy, when the owner sends the same upload again ticked" do
      sign_in_as_owner
      send_form public: "0"
      approve Book.sole, removing: [ "The End" ]

      send_form public: "1"

      expect(response).to redirect_to(root_path)
      expect(Book.sole).to be_public
    end

    it "never makes a public book private when the upload is sent again unticked" do
      sign_in_as_owner
      send_form public: "1"

      send_form public: "0"

      expect(Book.sole).to be_public
    end

    it "keeps the box ticked when the form is refused because the page was open too long" do
      sign_in_as_owner
      ActionController::Base.allow_forgery_protection = true

      post books_path, params: { epub: uploaded_epub(path), public: "1", authenticity_token: "stale" }, headers: { "Referer" => new_book_url }

      expect(response).to redirect_to(new_book_url)
      follow_redirect!
      expect(response.body).to include("This page was open too long.")
      expect(checkbox["checked"]).to be_present
      expect(Book.count).to eq(0)

      get new_book_path
      expect(checkbox["checked"]).to be_nil
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    { "locked" => [ { encryption: "locked" }, "locked with DRM" ],
      "not an EPUB" => [ { extra_files: { "META-INF/container.xml" => "" } }, "valid EPUB" ] }.each do |refusal, (contents, message)|
      it "keeps the box ticked for the next file when the first is #{refusal}" do
        sign_in_as_owner

        post books_path, params: { epub: uploaded_epub(build_epub(**contents)), public: "1" }
        follow_redirect!
        expect(response.body).to include(message)
        expect(checkbox["checked"]).to be_present
        expect(Book.count).to eq(0)

        send_form public: checkbox["value"]
        expect(Book.sole).to be_public
      end
    end

    it "forgets the tick of a refused file on the next visit to the form" do
      sign_in_as_owner
      post books_path, params: { epub: uploaded_epub(build_epub(encryption: "locked")), public: "1" }
      follow_redirect!

      get new_book_path

      expect(checkbox["checked"]).to be_nil
    end

    it "keeps the box unticked when an unticked file is refused" do
      sign_in_as_owner

      post books_path, params: { epub: uploaded_epub(build_epub(encryption: "locked")), public: "0" }
      follow_redirect!

      expect(response.body).to include("locked with DRM")
      expect(checkbox["checked"]).to be_nil
    end

    it "offers no checkbox to anyone else after a refused file sent with a public param" do
      post books_path, params: { epub: uploaded_epub(build_epub(encryption: "locked")), public: "1" }
      follow_redirect!

      expect(response.body).to include("locked with DRM")
      expect(checkbox).to be_nil
    end

    it "leaves another grown-up's Gutenberg book as it is when the owner uploads the same one ticked" do
      approve_peter_pan
      sign_in_as_owner

      post books_path, params: { epub: uploaded_epub(peter_pan_fixture), public: "1" }

      expect(Book.sole).not_to be_public
      expect(flash[:notice]).to eq("Peter Pan is in your library.")
    end
  end
end
