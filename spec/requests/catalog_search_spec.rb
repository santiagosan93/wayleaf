require "rails_helper"

RSpec.describe "Finding a book in the catalog" do
  let(:uploader) { create_grown_up(name: "Uploader", email: "up@example.com") }

  def search_for(words)
    get new_book_path(q: words)
    expect(response).to have_http_status(:ok)
  end

  def titles
    Nokogiri::HTML(response.body).css("ul li p.font-medium").map(&:text)
  end

  def gutenberg_link_in(container)
    Nokogiri::HTML(response.body).at_xpath("//#{container}//a[starts-with(@href, 'https://www.gutenberg.org')]")
  end

  def message_link
    gutenberg_link_in("p[contains(., 'Nobody has added a book matching')]")
  end

  def upload_box_link
    gutenberg_link_in("section[h2 = 'Upload an EPUB or PDF']")
  end

  before do
    create_book(uploader: uploader, title: "Peter Pan", author: "J. M. Barrie", gutenberg_id: 16)
    create_book(uploader: uploader, title: "Alice's Adventures in Wonderland", author: "Lewis Carroll", gutenberg_id: 11)
    create_book(uploader: uploader, title: "Half Done", author: "Someone", gutenberg_id: 120, approved: false)
    create_book(uploader: uploader, title: "Peter Rabbit Private Copy", gutenberg_id: nil)
    get "/auth/google_oauth2/callback"
  end

  it "shows only the well-loved classics already in the catalog before typing" do
    get new_book_path

    expect(response.body).to include("Well-loved classics")
    expect(titles).to eq([ "Peter Pan", "Alice's Adventures in Wonderland" ])
  end

  it "matches the title or the author without regard to case" do
    search_for "pETER"
    expect(titles).to eq([ "Peter Pan" ])

    search_for "carroll"
    expect(titles).to eq([ "Alice's Adventures in Wonderland" ])
  end

  it "does not offer books that have no approved chapter list or are private" do
    search_for "half"
    expect(response.body).to include("Nobody has added a book matching")

    search_for "private copy"
    expect(response.body).to include("Nobody has added a book matching")
  end

  it "offers a public book that did not come from Project Gutenberg" do
    create_book(uploader: uploader, title: "Shared Family Story", public: true)

    search_for "shared family"

    expect(titles).to eq([ "Shared Family Story" ])
  end

  it "adds a found book to the library with one request and then shows it as added" do
    search_for "peter pan"
    expect(response.body).to include("Add to my library")

    post grown_up_books_path(book_id: Book.find_by!(title: "Peter Pan").id)

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("Peter Pan is in your library.")

    search_for "peter pan"

    expect(response.body).to include("In your library")
    expect(response.body).not_to include("Add to my library")
  end

  it "links to Project Gutenberg's own search in the nothing-found message and in the upload box" do
    search_for "Dracula"

    [ message_link, upload_box_link ].each do |link|
      expect(link.text).to eq("Search Project Gutenberg for “Dracula”")
      expect(link[:href]).to eq("https://www.gutenberg.org/ebooks/search/?query=Dracula")
      expect(link[:target]).to eq("_blank")
      expect(link[:rel]).to eq("noopener noreferrer")
    end

    expect(response.body).to include("Choose an EPUB or PDF to upload")
  end

  it "builds Gutenberg's search link from the words typed, escaping special characters" do
    search_for "tom & jerry"

    [ message_link, upload_box_link ].each do |link|
      expect(link.text).to eq("Search Project Gutenberg for “tom & jerry”")
      expect(link[:href]).to eq("https://www.gutenberg.org/ebooks/search/?query=tom+%26+jerry")
    end
  end

  it "does not show the Gutenberg link when search finds something" do
    search_for "peter pan"

    expect(response.body).not_to include("gutenberg.org")
  end

  it "does not show the Gutenberg link before anything is searched" do
    [ new_book_path, new_book_path(q: "  ") ].each do |path|
      get path

      expect(response.body).to include("Well-loved classics")
      expect(response.body).not_to include("gutenberg.org")
    end
  end

  it "refuses to add a book that is not in the catalog" do
    private_book = Book.find_by!(title: "Peter Rabbit Private Copy")

    post grown_up_books_path(book_id: private_book.id)

    expect(response).to redirect_to(new_book_path)
    expect(flash[:alert]).to eq("That book isn't in Wayleaf's catalog.")
    expect(GrownUpBook.count).to eq(0)
  end
end
