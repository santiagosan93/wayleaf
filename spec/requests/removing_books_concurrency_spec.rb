require "rails_helper"

RSpec.describe "Removing a book while another tab uses it", :concurrent, type: :request do
  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }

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

  def shelf_with_groups
    shelf = uploaded_shelf
    3.times { |number| shelf.reading_groups.create!(name: "Group #{number + 1}", age_range: "4_5") }
    shelf
  end

  def edit_group(session, group)
    lambda do
      session.patch "/reading_groups/#{group.id}", params: { reading_group: { name: "Renamed", age_range: "8_10", score_mode: "team" } }
      session.response
    end
  end

  def remove_group(session, group)
    lambda do
      session.delete "/reading_groups/#{group.id}"
      session.response
    end
  end

  def add_pictures_and_sections(pack)
    lambda do
      6.times { |number| pack.picture_for("position" => number + 1, "kind" => "scene") }
      ActivitySection.keys.each { |key| pack.section_for(key) }
    rescue ActiveRecord::RecordInvalid, ActiveRecord::InvalidForeignKey
      :pack_gone
    end
  end

  it "removes the book while a job adds pictures and sections to one of its packs" do
    session = signed_in_session

    20.times do
      shelf = uploaded_shelf
      pack = making_pack(shelf.book.chapters.first)

      removed, = concurrently(remove(session, shelf), add_pictures_and_sections(pack))

      expect([ removed.status, removed.location ]).to eq([ 303, "http://www.example.com/" ])
      expect(Book.exists?(shelf.book_id)).to be(false)
      expect(Picture.where(chapter_pack_id: pack.id)).to be_empty
    end
  end

  it "removes the book while one of its groups is being edited" do
    first, second = Array.new(2) { signed_in_session }

    20.times do
      shelf = shelf_with_groups

      removed, = concurrently(remove(first, shelf), edit_group(second, shelf.reading_groups.last))

      expect([ removed.status, removed.location ]).to eq([ 303, "http://www.example.com/" ])
      expect(GrownUpBook.exists?(shelf.id)).to be(false)
      expect(ReadingGroup.where(grown_up_book_id: shelf.id)).to be_empty
    end
  end

  it "removes the book while one of its groups is being removed" do
    first, second = Array.new(2) { signed_in_session }

    20.times do
      shelf = shelf_with_groups

      removed, = concurrently(remove(first, shelf), remove_group(second, shelf.reading_groups.last))

      expect([ removed.status, removed.location ]).to eq([ 303, "http://www.example.com/" ])
      expect(GrownUpBook.exists?(shelf.id)).to be(false)
      expect(ReadingGroup.where(grown_up_book_id: shelf.id)).to be_empty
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

  it "either makes the group or says the book is gone when the book is removed at the same moment" do
    first, second = Array.new(2) { signed_in_session }

    20.times do
      shelf = uploaded_shelf

      removed, created = concurrently(remove(first, shelf), create_group(second, shelf))

      expect(removed.status).to eq(303)
      expect([ 302, 303 ]).to include(created.status)
      expect(created.location).to start_with("http://www.example.com/")
      expect(GrownUpBook.exists?(shelf.id)).to be(false)
      expect(ReadingGroup.where(grown_up_book_id: shelf.id)).to be_empty
    end
  end
end
