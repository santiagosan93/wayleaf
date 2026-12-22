require "rails_helper"

RSpec.describe "Book requests racing the removal of the book", :concurrent, type: :request do
  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }

  def fresh_record
    alex.shelve!(create_book(uploader: alex, title: "Our own story"))
  end

  def removal_paths(shelf)
    { "the book" => "/grown_up_books/#{shelf.id}" }
  end

  describe "opening the library" do
    def send_request(session, _shelf)
      session.get "/"
    end

    it_behaves_like "a request racing a removal", reads: "grown_up_books", removing: [ "the book" ]
  end

  describe "opening the book page" do
    def send_request(session, shelf)
      session.get "/grown_up_books/#{shelf.id}"
    end

    it_behaves_like "a request racing a removal", reads: "grown_up_books", removing: [ "the book" ]
  end

  describe "opening the new-group form" do
    def send_request(session, shelf)
      session.get "/grown_up_books/#{shelf.id}/reading_groups/new"
    end

    it_behaves_like "a request racing a removal", reads: "grown_up_books", removing: [ "the book" ]
  end

  describe "removing the book" do
    def send_request(session, shelf)
      session.delete "/grown_up_books/#{shelf.id}"
    end

    it_behaves_like "a request racing a removal", reads: "grown_up_books", removing: [ "the book" ]
  end

  context "with chapters still to check" do
    def fresh_record
      alex.shelve!(create_book(uploader: alex, title: "Our own story", approved: false))
    end

    describe "opening the chapter check" do
      def send_request(session, shelf)
        session.get "/books/#{shelf.book_id}/chapters"
      end

      it_behaves_like "a request racing a removal", reads: "books", removing: [ "the book" ]
    end

    describe "approving the chapters" do
      def send_request(session, shelf)
        session.post "/books/#{shelf.book_id}/chapter_approval", params: { shown_chapter_ids: Chapter.where(book_id: shelf.book_id).ids }
      end

      it_behaves_like "a request racing a removal", reads: "books", removing: [ "the book" ]

      it "sends the grown-up to the library saying the book is gone when the book is removed just after the request read it" do
        requester, remover = Array.new(2) { signed_in_session }
        shelf = fresh_record

        pausing_after_read("books", 1, request: -> { send_request(requester, shelf) }, meanwhile: -> { remover.delete("/grown_up_books/#{shelf.id}") })

        expect(requester.response.status).to eq(303)
        expect(requester.response.location).to eq("http://www.example.com/")
        expect(requester.flash[:notice]).to eq("That book is already out of your library.")
        expect(Book.exists?(shelf.book_id)).to be(false)
      end
    end
  end
end
