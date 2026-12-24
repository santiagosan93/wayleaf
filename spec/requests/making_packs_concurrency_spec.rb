require "rails_helper"

RSpec.describe "Making a pack at the same moment", :concurrent, type: :request do
  include ActiveJob::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let!(:leo) { alex.shelve!(book).reading_groups.create!(name: "Saturdays with Leo", age_range: "4_5") }

  def click(session, group)
    -> { session.post "/reading_groups/#{group.id}/chapters/#{chapter.id}/pack" }
  end

  def make_jobs
    enqueued_jobs.select { |job| job["job_class"] == "MakePackJob" }
  end

  it "makes one pack and starts one job when two tabs click the same chapter" do
    first, second = Array.new(2) { signed_in_session }

    10.times do
      ChapterPack.destroy_all
      clear_enqueued_jobs

      concurrently(click(first, mia), click(second, mia))

      expect(ChapterPack.count).to eq(1)
      expect(make_jobs.size).to eq(1)
    end
  end

  it "makes one pack and starts one job when two groups of the same age range click at once" do
    first, second = Array.new(2) { signed_in_session }

    10.times do
      ChapterPack.destroy_all
      clear_enqueued_jobs

      concurrently(click(first, mia), click(second, leo))

      expect(ChapterPack.count).to eq(1)
      expect(make_jobs.size).to eq(1)
    end
  end

  it "keeps making the pack when a second group clicks just as the job finds the first group's sections finished" do
    mia.update!(sections: [ "before_reading" ])
    pack = make_pack(mia, chapter)
    pack.keep_working!
    clear_enqueued_jobs

    _, outcome = pausing_after_read("chapter_packs", 2,
      request: -> { MakePackJob.perform_now(pack.id) },
      meanwhile: -> { Packs::Request.call(leo, chapter) })

    expect(outcome).to eq(:making)
    expect(Packs::Status.of(leo, chapter)).to eq(:making)

    drain_jobs

    expect(pack.pack_sections.reload.map(&:key)).to match_array(ActivitySection.keys)
    expect(Packs::Status.of(leo, chapter)).to eq(:ready)
  end

  it "draws a picture once when two jobs for it run at once" do
    pack = ChapterPack.for(chapter, "4_5")
    drain_jobs { MakePackJob.perform_later(pack.id) }
    pack.pictures.destroy_all
    calls = @fake_ai.calls

    concurrently(*Array.new(2) { -> { Packs::DrawPicture.call(ChapterPack.find(pack.id), 1) } })

    expect(pack.pictures.reload.map(&:position)).to eq([ 1 ])
    expect(@fake_ai.calls - calls).to eq(1)
  end

  it "writes a section once when two jobs for it run at once" do
    pack = ChapterPack.for(chapter, "4_5")
    drain_jobs { MakePackJob.perform_later(pack.id) }
    calls = @fake_ai.calls

    concurrently(*Array.new(2) { -> { Packs::WriteSection.call(ChapterPack.find(pack.id), "play") } })

    expect(pack.pack_sections.reload.map(&:key)).to eq([ "play" ])
    expect(@fake_ai.calls - calls).to eq(1)
  end
end
