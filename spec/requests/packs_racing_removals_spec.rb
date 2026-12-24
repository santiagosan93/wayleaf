require "rails_helper"

RSpec.describe "Pack requests racing the removal of the group or its book", :concurrent, type: :request do
  include ActiveJob::TestHelper

  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }

  def fresh_record
    book = create_book(uploader: alex, title: "Our own story")
    group = alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5")
    stored_pack(book.chapters.first)
    group
  end

  def removal_paths(group)
    { "the group" => "/reading_groups/#{group.id}", "its book" => "/grown_up_books/#{group.grown_up_book_id}" }
  end

  def pack_of(group)
    ChapterPack.joins(:chapter).find_by(chapters: { book_id: group.book.id })
  end

  def path_of(group)
    "/reading_groups/#{group.id}/chapters/#{group.book.chapters.first.id}/pack"
  end

  describe "opening the preview" do
    def send_request(session, group)
      session.get path_of(group)
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "downloading the PDF" do
    def send_request(session, group)
      session.get "#{path_of(group)}/pdf"
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "leaving a picture out" do
    def send_request(session, group)
      session.patch "/reading_groups/#{group.id}/pictures/#{pack_of(group).pictures.first.id}", params: { on: true }
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "trying a picture again" do
    def send_request(session, group)
      picture = pack_of(group).pictures.first
      picture.update!(status: :refused)
      session.post "/reading_groups/#{group.id}/pictures/#{picture.id}/retry", as: :turbo_stream
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
    it_behaves_like "a request racing a removal", reads: "pictures", removing: [ "its book" ]
  end
end
