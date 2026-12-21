require "rails_helper"

RSpec.describe "Finding a book in the catalog" do
  let(:uploader) { create_grown_up(name: "Uploader", email: "up@example.com") }

  def search_for(words)
    visit new_book_path
    fill_in "Search by title or author", with: words
    click_button "Search"
  end

  before do
    create_book(uploader: uploader, title: "Peter Pan", author: "J. M. Barrie", gutenberg_id: 16)
    create_book(uploader: uploader, title: "Alice's Adventures in Wonderland", author: "Lewis Carroll", gutenberg_id: 11)
    create_book(uploader: uploader, title: "Half Done", author: "Someone", gutenberg_id: 120, approved: false)
    create_book(uploader: uploader, title: "Peter Rabbit Private Copy", gutenberg_id: nil)
    mock_google_sign_in(name: "Sam Lee", email: "sam@example.com")
    visit root_path
    click_button "Sign in with Google"
  end

  it "shows only the well-loved classics already in the catalog before typing" do
    visit new_book_path

    expect(page).to have_text("Well-loved classics")
    expect(page).to have_css("li", text: "Peter Pan")
    expect(page).to have_css("li", text: "Alice's Adventures in Wonderland")
    expect(page).to have_no_text("Half Done")
    expect(page).to have_no_text("Private Copy")
    expect(all("ul li p.font-medium").map(&:text)).to eq([ "Peter Pan", "Alice's Adventures in Wonderland" ])
  end

  it "matches the title or the author without regard to case" do
    search_for "pETER"
    expect(page).to have_css("li", text: "Peter Pan")
    expect(page).to have_no_text("Private Copy")

    search_for "carroll"
    expect(page).to have_css("li", text: "Alice's Adventures in Wonderland")
    expect(page).to have_no_text("Peter Pan")
  end

  it "does not offer books that have no approved chapter list or are private" do
    search_for "half"
    expect(page).to have_text("Nobody has added a book matching")

    search_for "private copy"
    expect(page).to have_text("Nobody has added a book matching")
  end

  it "adds a found book to the library with one click and then shows it as added" do
    search_for "peter pan"
    click_button "Add to my library"

    expect(page).to have_current_path(root_path)
    expect(page).to have_text("Peter Pan is in your library.")

    search_for "peter pan"
    expect(page).to have_text("In your library")
    expect(page).to have_no_button("Add to my library")
  end

  it "builds Gutenberg's search link from the words typed, escaping special characters" do
    search_for "tom & jerry"

    link = find_link("Search Project Gutenberg for “tom & jerry”")
    expect(link[:href]).to eq("https://www.gutenberg.org/ebooks/search/?query=tom+%26+jerry")
  end

  it "does not show the Gutenberg link when search finds something" do
    search_for "peter pan"

    expect(page).to have_no_link(href: /gutenberg\.org/)
  end

  it "refuses to add a book that is not in the catalog" do
    private_book = Book.find_by!(title: "Peter Rabbit Private Copy")

    page.driver.submit :post, grown_up_books_path(book_id: private_book.id), {}

    expect(page.status_code).to eq(404)
    expect(GrownUpBook.count).to eq(0)
  end
end
