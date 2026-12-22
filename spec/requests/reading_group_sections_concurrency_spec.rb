require "rails_helper"

RSpec.describe "Ticking sections at the same time", :concurrent, type: :request do
  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_book(uploader: alex, title: "Peter Pan", gutenberg_id: 16) }
  let!(:group) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }

  def signed_in_session
    session = open_session
    session.get "/auth/google_oauth2/callback"
    session
  end

  def sessions(count)
    Array.new(count) { signed_in_session }
  end

  def tick(session, key, on)
    -> { session.patch "/reading_groups/#{group.id}/sections/#{key}", params: { on: on } }
  end

  it "keeps two different sections that were unticked together" do
    first, second = sessions(2)

    10.times do
      group.update!(sections: ActivitySection.keys)

      concurrently(tick(first, "making", false), tick(second, "play", false))

      expect(group.reload.sections).to eq(ActivitySection.keys - %w[ making play ])
    end
  end

  it "does not let an older tick undo a newer untick of another section" do
    first, second = sessions(2)

    10.times do
      group.update!(sections: %w[ play ])

      concurrently(tick(first, "making", true), tick(second, "play", false))

      expect(group.reload.sections).to eq(%w[ making ])
    end
  end

  it "ends up the same when one tick is sent twice" do
    first, second = sessions(2)
    group.update!(sections: [])

    concurrently(tick(first, "play", true), tick(second, "play", true))

    expect(group.reload.sections).to eq(%w[ play ])
  end
end
