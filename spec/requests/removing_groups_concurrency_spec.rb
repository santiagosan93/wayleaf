require "rails_helper"

RSpec.describe "Removing a reading group while another tab uses it", :concurrent, type: :request do
  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let!(:shelf) { alex.shelve!(create_book(uploader: alex, title: "Peter Pan")) }

  def new_group
    shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5")
  end

  def remove(session, group)
    lambda do
      session.delete "/reading_groups/#{group.id}"
      session.response
    end
  end

  def edit(session, group)
    lambda do
      session.patch "/reading_groups/#{group.id}", params: { reading_group: { name: "Renamed", age_range: "8_10" } }
      session.response
    end
  end

  def landing_pages
    [ "http://www.example.com/grown_up_books/#{shelf.id}", "http://www.example.com/" ]
  end

  it "sends both tabs to a page that explains when they remove the same group together" do
    first, second = Array.new(2) { signed_in_session }

    20.times do
      group = new_group

      responses = concurrently(remove(first, group), remove(second, group))

      expect(responses.map(&:status)).to all(eq(303))
      expect(responses.map(&:location)).to all(be_in(landing_pages))
      expect(ReadingGroup.exists?(group.id)).to be(false)
    end
  end

  it "removes the group and sends the editing tab to a page that explains when an edit races the removal" do
    first, second = Array.new(2) { signed_in_session }

    20.times do
      group = new_group

      removed, edited = concurrently(remove(first, group), edit(second, group))

      expect(removed.status).to eq(303)
      expect(removed.location).to be_in(landing_pages)
      expect(edited.status).to eq(303)
      expect(edited.location).to be_in([ "http://www.example.com/reading_groups/#{group.id}", "http://www.example.com/" ])
      expect(ReadingGroup.exists?(group.id)).to be(false)
    end
  end
end
