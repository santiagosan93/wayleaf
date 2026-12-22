require "rails_helper"

RSpec.describe "Adding a book from an EPUB" do
  def sign_in_as(name:, email:)
    mock_google_sign_in(name: name, email: email)
    visit root_path
    click_button "Sign in with Google"
  end

  def upload(path)
    visit new_book_path
    attach_file "EPUB file", path
    click_button "Upload book"
  end

  def mark_for_removal(*titles)
    titles.each { |title| check "Remove #{title}", exact: true }
  end

  def approve_peter_pan
    upload peter_pan_fixture
    mark_for_removal "Peter Pan", "[PETER AND WENDY]", "Contents", "THE FULL PROJECT GUTENBERG™ LICENSE"
    click_button "Approve chapter list"
  end

  before { sign_in_as(name: "Alex Rivera", email: "alex@example.com") }

  it "finds nothing for a book nobody added and links to Gutenberg's own search" do
    visit new_book_path
    fill_in "Search by title or author", with: "Peter Pan"
    click_button "Search"

    expect(page).to have_text("Nobody has added a book matching “Peter Pan” yet.")
    link = find_link("Search Project Gutenberg for “Peter Pan”")
    expect(link[:href]).to eq("https://www.gutenberg.org/ebooks/search/?query=Peter+Pan")
    expect(link[:target]).to eq("_blank")
    expect(page).to have_button("Upload book")
  end

  it "checks the chapter list of an uploaded Gutenberg book, drops the extras, and shows its cover in the library" do
    upload peter_pan_fixture

    expect(page).to have_text("Check the chapters of Peter Pan")
    expect(page).to have_css("li[id^='chapter_']", count: 21)
    chapter_one = Book.find_by!(gutenberg_id: 16).chapters.find_by!(position: 4)

    within("#chapter_#{chapter_one.id}") do
      expect(page).to have_text("Chapter I. PETER BREAKS THROUGH")
      expect(page).to have_text("All children, except one, grow up.")
    end

    mark_for_removal "Peter Pan", "[PETER AND WENDY]", "Contents", "THE FULL PROJECT GUTENBERG™ LICENSE"

    expect(page).to have_css("li[id^='chapter_']", count: 21)
    expect(page).to have_checked_field("Remove Contents", exact: true)
    expect(Book.find_by!(gutenberg_id: 16).chapters.count).to eq(21)

    click_button "Approve chapter list"

    expect(page).to have_current_path(root_path)
    expect(page).to have_text("Peter Pan is in your library.")
    expect(page).to have_css("img[alt='Cover of Peter Pan']")
    peter_pan = Book.find_by!(gutenberg_id: 16)
    expect(peter_pan.chapters.pluck(:position)).to eq((1..17).to_a)
    expect(peter_pan.chapters.first.title).to eq("Chapter I. PETER BREAKS THROUGH")
  end

  it "keeps a chapter that was ticked for removal and then unticked" do
    upload build_epub(title: "Tiny Tale")
    check "Remove The Beginning", exact: true
    uncheck "Remove The Beginning", exact: true

    click_button "Approve chapter list"

    expect(Book.find_by!(title: "Tiny Tale").chapters.count).to eq(3)
  end

  it "leaves the library showing a placeholder cover for a book without one" do
    upload build_epub(title: "Tiny Tale")
    click_button "Approve chapter list"

    within("li", text: "Tiny Tale") do
      expect(page).to have_css("[data-cover]", text: "Tiny Tale")
      expect(page).to have_no_css("img")
    end
  end

  it "keeps a library visible until the chapters are approved" do
    upload build_epub(title: "Tiny Tale")
    visit root_path

    expect(page).to have_link("Check chapters")
    click_link "Check chapters"
    expect(page).to have_text("Check the chapters of Tiny Tale")
  end

  it "does not approve a book with every chapter ticked for removal" do
    upload build_epub(chapters: [ { title: "Only", body: "Text." } ])
    mark_for_removal "Only"
    click_button "Approve chapter list"

    expect(page).to have_text("Keep at least one chapter before approving.")
    expect(page).to have_css("li[id^='chapter_']", count: 1)
    expect(Book.find_by!(title: "Tiny Tale")).not_to be_chapters_approved
  end

  it "lets a second grown-up find the Gutenberg book and add it without a chapter check" do
    approve_peter_pan
    upload build_epub(title: "My Private Story", author: "Mia Writer")
    click_button "Approve chapter list"
    click_button "Sign out"

    sign_in_as(name: "Sam Lee", email: "sam@example.com")
    visit new_book_path

    expect(page).to have_text("Well-loved classics")
    within("li", text: "Peter Pan") { expect(page).to have_button("Add to my library") }
    expect(page).to have_no_text("My Private Story")

    fill_in "Search by title or author", with: "barrie"
    click_button "Search"
    click_button "Add to my library"

    expect(page).to have_current_path(root_path)
    expect(page).to have_css("img[alt='Cover of Peter Pan']")
    expect(page).to have_no_link("Check chapters")
    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(Book.find_by!(gutenberg_id: 16).chapters.count).to eq(17)

    visit new_book_path
    fill_in "Search by title or author", with: "private story"
    click_button "Search"
    expect(page).to have_text("Nobody has added a book matching")
  end

  it "reuses the stored copy when a second grown-up uploads a Gutenberg book already in the catalog" do
    approve_peter_pan
    click_button "Sign out"
    sign_in_as(name: "Sam Lee", email: "sam@example.com")

    upload peter_pan_fixture

    expect(page).to have_current_path(root_path)
    expect(page).to have_text("Peter Pan is in your library.")
    expect(Book.where(gutenberg_id: 16).count).to eq(1)
  end

  it "keeps books the first grown-up has not approved out of search" do
    upload peter_pan_fixture
    click_button "Sign out"
    sign_in_as(name: "Sam Lee", email: "sam@example.com")

    visit new_book_path
    fill_in "Search by title or author", with: "peter"
    click_button "Search"

    expect(page).to have_text("Nobody has added a book matching")
  end

  it "keeps another grown-up's chapter check out of reach" do
    upload build_epub(title: "Tiny Tale")
    book = Book.find_by!(title: "Tiny Tale")
    click_button "Sign out"
    sign_in_as(name: "Sam Lee", email: "sam@example.com")

    visit book_chapters_path(book)

    expect(page.status_code).to eq(404)
  end

  it "refuses a DRM-locked book with a clear message" do
    locked = %(<encryption xmlns="urn:oasis:names:tc:opendocument:xmlns:container" xmlns:enc="http://www.w3.org/2001/04/xmlenc#"><enc:EncryptedData><enc:EncryptionMethod Algorithm="http://www.w3.org/2001/04/xmlenc#aes128-cbc"/></enc:EncryptedData></encryption>)

    upload build_epub(encryption: locked)

    expect(page).to have_text("locked with DRM")
    expect(page).to have_text("Standard Ebooks")
    expect(page).to have_text("Project Gutenberg")
    expect(Book.count).to eq(0)
  end

  it "refuses a file that is not an EPUB" do
    path = File.join(Dir.mktmpdir, "notes.epub")
    File.write(path, "plain text")

    upload path

    expect(page).to have_text("This file isn't a valid EPUB.")
    expect(Book.count).to eq(0)
  end

  it "asks for a file when none is chosen" do
    visit new_book_path
    click_button "Upload book"

    expect(page).to have_text("Choose an EPUB file to upload.")
  end

  it "shows book text as plain text, never as markup" do
    upload build_epub(title: "&lt;i&gt;Bold&lt;/i&gt; Title", chapters: [ { title: "&lt;b&gt;One&lt;/b&gt;", body: "&lt;script&gt;alert(1)&lt;/script&gt;" } ])

    expect(page).to have_text("<script>alert(1)</script>")
    expect(page).to have_no_css("main script")
    expect(page).to have_text("Check the chapters of <i>Bold</i> Title")
  end
end
