require "rails_helper"

RSpec.describe "Opening chapters at the same moment", :concurrent, type: :request do
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_book(uploader: alex, title: "Four chapters", chapter_titles: %w[ One Two Three Four ]) }
  let!(:mia) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }

  def chapter(number)
    book.chapters.find_by!(position: number)
  end

  def click(session, number)
    -> { session.post "/reading_groups/#{mia.id}/chapters/#{chapter(number).id}/pack" }
  end

  def requested_positions
    ChapterPack.joins(:chapter).pluck("chapters.position").sort
  end

  def nearly_made(number)
    pack = stored_pack(chapter(number))
    pack.pack_sections.last.update!(status: :pending)
    pack.keep_working!
    pack
  end

  def finishing(pack)
    -> do
      pack.pack_sections.pending.update_all(status: "written")
      MakePackJob.perform_now(pack.id)
      :finished
    end
  end

  def rows_offering_a_pack
    sent = capture_turbo_stream_broadcasts(mia).select { |stream| stream.at_css("button") }
    sent.map { |stream| stream["target"] }.uniq
  end

  it "starts only chapters 1 and 2 when every chapter is clicked at once" do
    sessions = Array.new(4) { signed_in_session }

    10.times do
      ChapterPack.destroy_all
      clear_enqueued_jobs

      concurrently(*sessions.each.with_index(1).map { |session, number| click(session, number) })

      expect(requested_positions).to eq([ 1, 2 ])
      expect(make_jobs.size).to eq(2)
    end
  end

  it "either starts the next chapter or leaves it untouched when it is clicked as the pack that opens it finishes" do
    session = signed_in_session

    10.times do
      ChapterPack.destroy_all
      clear_enqueued_jobs
      pack = nearly_made(1)

      concurrently(finishing(pack), click(session, 3))

      expect(pack.reload).to be_made
      expect(requested_positions.size).to eq(1 + make_jobs.size)
      expect(requested_positions).to eq([ 1 ]).or eq([ 1, 3 ])
    end
  end

  it "writes nothing when the pack finishes just after the request has read how far the packs are" do
    pack = nearly_made(1)

    outcome, finished = pausing_after_read("pack_sections", 1,
      request: -> { Packs::Request.call(mia, chapter(3)) },
      meanwhile: finishing(pack))

    expect(finished).to eq(:finished)
    expect(outcome).to eq(:locked)
    expect(requested_positions).to eq([ 1 ])
    expect(make_jobs).to be_empty
    expect(Packs::Request.call(mia, chapter(3))).to eq(:started)
  end

  it "starts the chapter when the pack finishes just before the request reads how far the packs are" do
    pack = nearly_made(1)

    outcome, finished = pausing_after_read("chapter_packs", 1,
      request: -> { Packs::Request.call(mia, chapter(3)) },
      meanwhile: finishing(pack))

    expect(finished).to eq(:finished)
    expect(outcome).to eq(:started)
    expect(requested_positions).to eq([ 1, 3 ])
  end

  it "tells open pages about both newly opened chapters when two packs finish at once" do
    10.times do
      ChapterPack.destroy_all
      ActionCable.server.pubsub.clear
      packs = [ nearly_made(1), nearly_made(2) ]

      concurrently(*packs.map { |pack| finishing(pack) })

      expect(rows_offering_a_pack).to include("chapter_#{chapter(3).id}", "chapter_#{chapter(4).id}")
    end
  end

  [ 2, 3, 4, 5 ].each do |read|
    it "tells open pages about both when one pack finishes just after read #{read} of the packs by the job finishing the other" do
      first, second = nearly_made(1), nearly_made(2)

      _, finished = pausing_after_read("chapter_packs", read, request: finishing(first), meanwhile: finishing(second))

      expect(finished).to eq(:finished)
      expect([ first.reload, second.reload ]).to all(be_made)
      expect(rows_offering_a_pack).to include("chapter_#{chapter(3).id}", "chapter_#{chapter(4).id}")
    end
  end

  it "keeps to two chapters when a section is ticked as a chapter that only ready packs opened is started" do
    session, other_tab = signed_in_session, signed_in_session
    tick = -> { other_tab.patch "/reading_groups/#{mia.id}/sections/play", params: { on: true } }

    10.times do
      ChapterPack.destroy_all
      clear_enqueued_jobs
      mia.set_section!("play", false)
      [ 1, 2 ].each { |number| ready_but_for_play(number) }

      concurrently(click(session, 3), tick)

      states = Packs::Status.for(mia.reload).values
      started = make_jobs.size
      expect(requested_positions).to eq([ 1, 2, 3 ].first(2 + started))
      expect(states).to eq(started.zero? ? %i[ missing missing locked locked ] : %i[ missing locked missing locked ])
    end
  end

  def ready_but_for_play(number)
    pack = stored_pack(chapter(number), sections: ActivitySection.keys - [ "play" ])
    pack.update_columns(requested_sections: ActivitySection.keys, updated_at: 1.hour.ago)
  end

  it "records a pack as made once when two of its jobs find it finished together" do
    10.times do
      ChapterPack.destroy_all
      pack = stored_pack(chapter(1))

      recorded = concurrently(*Array.new(3) { -> { ChapterPack.find(pack.id).record_made! } })

      expect(recorded.count(true)).to eq(1)
    end
  end
end
