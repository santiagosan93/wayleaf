require "rails_helper"

RSpec.describe "Choosing pictures at the same moment", :concurrent, type: :request do
  include ActiveJob::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let!(:leo) { alex.shelve!(book).reading_groups.create!(name: "Saturdays with Leo", age_range: "4_5") }
  let!(:pack) { stored_pack(chapter) }

  def toggle(session, group, picture, on)
    -> { session.patch "/reading_groups/#{group.id}/pictures/#{picture.id}", params: { on: on } }
  end

  it "keeps both of two quick toggles" do
    first, second = Array.new(2) { signed_in_session }
    two, three = pack.pictures.where(position: [ 2, 3 ]).to_a

    10.times do
      LeftOutPicture.delete_all
      concurrently(toggle(first, mia, two, true), toggle(second, mia, three, true))

      expect(mia.left_out_ids).to contain_exactly(two.id, three.id)
    end
  end

  it "makes one row when two tabs leave the same picture out" do
    first, second = Array.new(2) { signed_in_session }
    two = pack.pictures.find_by!(position: 2)

    10.times do
      LeftOutPicture.delete_all
      concurrently(toggle(first, mia, two, true), toggle(second, mia, two, true))

      expect([ first.response.status, second.response.status ]).to eq([ 204, 204 ])
      expect(LeftOutPicture.count).to eq(1)
    end
  end

  it "draws once when two groups ask to try the same picture again at once" do
    first, second = Array.new(2) { signed_in_session }
    picture = pack.pictures.find_by!(position: 2)

    10.times do
      picture.update_columns(status: "refused", retry_token: nil, retry_started_at: nil)
      clear_enqueued_jobs

      concurrently(
        -> { first.post "/reading_groups/#{mia.id}/pictures/#{picture.id}/retry" },
        -> { second.post "/reading_groups/#{leo.id}/pictures/#{picture.id}/retry" }
      )

      expect(enqueued_jobs.count { |job| job["job_class"] == "RetryPictureJob" }).to eq(1)
    end
  end
end
