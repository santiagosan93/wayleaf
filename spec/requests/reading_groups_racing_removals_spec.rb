require "rails_helper"

RSpec.describe "Reading group requests racing the removal of the group or its book", :concurrent, type: :request do
  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }

  def fresh_record
    shelf = alex.shelve!(create_book(uploader: alex, title: "Our own story"))
    shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5")
  end

  def removal_paths(group)
    { "the group" => "/reading_groups/#{group.id}", "its book" => "/grown_up_books/#{group.grown_up_book_id}" }
  end

  describe "ticking a section" do
    def send_request(session, group)
      session.patch "/reading_groups/#{group.id}/sections/play", params: { on: false }
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "saving the edit form" do
    def send_request(session, group)
      session.patch "/reading_groups/#{group.id}", params: { reading_group: { name: "Renamed", age_range: "8_10" }, opened: { name: group.name, age_range: group.age_range } }
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "removing the group" do
    def send_request(session, group)
      session.delete "/reading_groups/#{group.id}"
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "creating a group" do
    def send_request(session, group)
      session.post "/grown_up_books/#{group.grown_up_book_id}/reading_groups", params: { reading_group: { name: "Another group", age_range: "4_5", creation_token: SecureRandom.uuid } }
    end

    it_behaves_like "a request racing a removal", reads: "grown_up_books", removing: [ "its book" ]
  end

  describe "making a pack" do
    def send_request(session, group)
      session.post "/reading_groups/#{group.id}/chapters/#{group.book.chapters.first.id}/pack"
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "opening the edit form" do
    def send_request(session, group)
      session.get "/reading_groups/#{group.id}/edit"
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "catching up the chapter list" do
    def send_request(session, group)
      session.get "/reading_groups/#{group.id}/chapter_list"
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end

  describe "opening the group page" do
    def send_request(session, group)
      session.get "/reading_groups/#{group.id}"
    end

    it_behaves_like "a request racing a removal", reads: "reading_groups", removing: [ "the group", "its book" ]
  end
end
