require "rails_helper"

RSpec.describe "Removing a book while another tab uses it", :concurrent, type: :request do
  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }

  def signed_in_session
    session = open_session
    session.get "/auth/google_oauth2/callback"
    session
  end

  def uploaded_shelf
    alex.shelve!(create_book(uploader: alex, title: "Our own story"))
  end

  def remove(session, shelf)
    lambda do
      session.delete "/grown_up_books/#{shelf.id}"
      session.response
    end
  end

  def create_group(session, shelf)
    lambda do
      session.post "/grown_up_books/#{shelf.id}/reading_groups", params: { reading_group: { name: "Bedtime with Mia", age_range: "4_5" } }
      session.response
    end
  end

  it "sends both tabs back to the library when they remove the same uploaded book together" do
    first, second = Array.new(2) { signed_in_session }

    10.times do
      shelf = uploaded_shelf

      responses = concurrently(remove(first, shelf), remove(second, shelf))

      expect(responses.map(&:status)).to all(eq(303))
      expect(responses.map(&:location)).to all(end_with("/"))
      expect(GrownUpBook.exists?(shelf.id)).to be(false)
      expect(Book.exists?(shelf.book_id)).to be(false)
    end
  end

  it "either makes the group or answers not found when the book is removed at the same moment" do
    first, second = Array.new(2) { signed_in_session }

    10.times do
      shelf = uploaded_shelf

      removed, created = concurrently(remove(first, shelf), create_group(second, shelf))

      expect(removed.status).to eq(303)
      expect([ 302, 404 ]).to include(created.status)
      expect(GrownUpBook.exists?(shelf.id)).to be(false)
      expect(ReadingGroup.where(grown_up_book_id: shelf.id)).to be_empty
    end
  end
end
