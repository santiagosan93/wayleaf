require "rails_helper"

RSpec.describe "Sending the same create-group request twice at once", :concurrent, type: :request do
  let!(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let!(:shelf) { alex.shelve!(create_book(uploader: alex, title: "Peter Pan")) }

  def create(session, token)
    lambda do
      session.post "/grown_up_books/#{shelf.id}/reading_groups", params: { reading_group: { name: "Bedtime with Mia", age_range: "4_5", creation_token: token } }
      session.response
    end
  end

  it "makes one group and sends both requests to it" do
    first, second = Array.new(2) { signed_in_session }

    10.times do |round|
      token = "replayed-#{round}"

      responses = concurrently(create(first, token), create(second, token))

      groups = shelf.reading_groups.where(creation_token: token)
      expect(groups.count).to eq(1)
      expect(responses.map(&:location)).to all(eq("http://www.example.com/reading_groups/#{groups.first.id}"))
    end
  end
end
