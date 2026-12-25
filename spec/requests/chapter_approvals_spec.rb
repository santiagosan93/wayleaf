require "rails_helper"

RSpec.describe "Approving a chapter list" do
  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_book(uploader: alex, approved: false, chapter_titles: [ "Contents", "One", "Two", "Licence" ]) }

  before do
    alex.grown_up_books.create!(book: book)
    mock_google_sign_in(name: alex.name, email: alex.email)
    get "/auth/google_oauth2/callback"
  end

  def chapter_id(title)
    book.chapters.find_by!(title: title).id
  end

  def ticked_titles
    response.parsed_body.css("input[name='remove_chapter_ids[]'][checked]").map { |box| book.chapters.find(box["value"]).title }
  end

  it "opens with the entries that don't look like chapters already ticked, and removes nothing yet" do
    book.chapters.where(title: %w[ One Two ]).update_all(text: "Once upon a time. " * 100)

    get book_chapters_path(book)

    expect(ticked_titles).to eq([ "Contents", "Licence" ])
    expect(book.chapters.count).to eq(4)
  end

  it "keeps the grown-up's own ticks, not the suggested ones, when the list is refused" do
    book.chapters.where.not(title: "Contents").delete_all

    post book_chapter_approval_path(book), params: { remove_chapter_ids: [ chapter_id("Contents") ] }

    expect(ticked_titles).to eq([ "Contents" ])
  end

  it "removes the ticked chapters, renumbers the rest and approves the book" do
    post book_chapter_approval_path(book), params: { remove_chapter_ids: [ chapter_id("Contents"), chapter_id("Licence") ] }

    expect(response).to redirect_to(root_path)
    expect(book.chapters.reload.map { |chapter| [ chapter.position, chapter.title ] }).to eq([ [ 1, "One" ], [ 2, "Two" ] ])
    expect(book.reload).to be_chapters_approved
  end

  it "keeps a chapter that was ticked and then unticked, because the browser sends nothing for it" do
    post book_chapter_approval_path(book), params: { remove_chapter_ids: [ chapter_id("Contents") ] }

    expect(book.chapters.reload.map(&:title)).to eq([ "One", "Two", "Licence" ])
  end

  it "refuses when every chapter is ticked, deleting and approving nothing" do
    post book_chapter_approval_path(book), params: { remove_chapter_ids: book.chapters.pluck(:id) }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(flash[:alert]).to eq("Keep at least one chapter before approving.")
    expect(book.chapters.reload.count).to eq(4)
    expect(book.reload).not_to be_chapters_approved
  end

  it "shows the refused list again with the submitted chapters still ticked" do
    ids = book.chapters.pluck(:id)

    post book_chapter_approval_path(book), params: { remove_chapter_ids: ids }

    ids.each { |id| expect(response.body).to match(/<input[^>]*value="#{id}"[^>]*checked/) }
  end

  it "ignores chapter ids from another book" do
    other = create_book(uploader: alex, title: "Other", approved: false, chapter_titles: [ "Elsewhere" ])

    post book_chapter_approval_path(book), params: { remove_chapter_ids: other.chapters.pluck(:id) }

    expect(response).to redirect_to(root_path)
    expect(other.chapters.reload.count).to eq(1)
    expect(book.chapters.reload.count).to eq(4)
  end

  it "ignores a malformed list of ids" do
    post book_chapter_approval_path(book), params: { remove_chapter_ids: { "a" => "b" } }

    expect(response).to redirect_to(root_path)
    expect(book.chapters.reload.count).to eq(4)
  end

  def shown_ids
    book.chapters.pluck(:id)
  end

  it "says so and deletes nothing when another holder approved different ticks first" do
    book.approve_chapters!(removing: [ chapter_id("Contents") ])

    post book_chapter_approval_path(book), params: { shown_chapter_ids: shown_ids, remove_chapter_ids: [ chapter_id("Licence") ] }

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to be_nil
    expect(flash[:alert]).to eq("Another grown-up with this book approved its chapter list first, so your changes weren't applied. #{book.title} is in your library with the chapter list they approved.")
    expect(book.chapters.reload.map(&:title)).to eq([ "One", "Two", "Licence" ])
  end

  it "shows the normal notice when the same ticks are submitted twice" do
    params = { shown_chapter_ids: shown_ids, remove_chapter_ids: [ chapter_id("Contents"), chapter_id("Licence") ] }

    post book_chapter_approval_path(book), params: params
    post book_chapter_approval_path(book), params: params

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to be_nil
    expect(flash[:notice]).to eq("#{book.title} is in your library.")
    expect(book.chapters.reload.map(&:title)).to eq([ "One", "Two" ])
  end

  it "says so when the shown chapter ids are missing on an already approved book" do
    book.approve_chapters!

    post book_chapter_approval_path(book), params: { remove_chapter_ids: [ chapter_id("One") ] }

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to include("approved its chapter list first")
    expect(book.chapters.reload.count).to eq(4)
  end

  it "does not let another grown-up approve the book or remove its chapters" do
    sam = create_grown_up(name: "Sam Lee", email: "sam@example.com", google_uid: "test-uid-sam@example.com")
    mock_google_sign_in(name: sam.name, email: sam.email)
    get "/auth/google_oauth2/callback"

    post book_chapter_approval_path(book), params: { remove_chapter_ids: [ chapter_id("One") ] }

    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("That book is already out of your library.")
    expect(book.chapters.reload.count).to eq(4)
    expect(book.reload).not_to be_chapters_approved
  end

  it "sends a tab left on the chapter check to the library with a notice once the book is removed" do
    shelf = alex.grown_up_books.find_by!(book: book)
    delete grown_up_book_path(shelf)

    get book_chapters_path(book)
    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("That book is already out of your library.")

    post book_chapter_approval_path(book), params: { remove_chapter_ids: [] }
    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("That book is already out of your library.")
  end

  it "no longer routes a delete to a single chapter" do
    delete "/books/#{book.id}/chapters/#{chapter_id('One')}"

    expect(response).to have_http_status(:not_found)
    expect(book.chapters.reload.count).to eq(4)
  end
end
