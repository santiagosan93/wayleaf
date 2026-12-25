require "rails_helper"

RSpec.describe "Making a pack while the AI account is out of service" do
  include ActiveJob::TestHelper
  include ActionCable::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let(:notice) { "We had to stop making this pack." }

  before { get "/auth/google_oauth2/callback" }

  def out_of_service_when(&condition)
    @fake_ai.on_ask { |name| raise Ai::OutOfService, "Google returned 402: credits are depleted" if condition.call(name) }
  end

  def click_and_drain
    post reading_group_chapter_pack_path(mia, chapter)
    drain_jobs
  end

  def row
    get reading_group_path(mia)
    response.parsed_body.at_css("#chapter_#{chapter.id}")
  end

  it "asks once per sheet, refuses nothing, and says so next to Make pack" do
    out_of_service_when { |name| name == "image" }

    click_and_drain

    expect(@fake_ai.image_prompts.size).to eq(3)
    expect(Sheet.all).to all(be_pending.and(have_attributes(attempts: 0)))
    expect(enqueued_jobs).to be_empty
    expect(row.text.squish).to include(notice, "Make pack")
    expect(row.text).not_to include("Making your pack")
  end

  it "makes the whole pack on the next click once the account works, with no waiting" do
    out_of_service_when { |name| name == "image" }
    click_and_drain
    out_of_service_when { false }

    click_and_drain

    expect(Sheet.all).to all(be_drawn)
    expect(pack_for(chapter).pictures).to all(be_drawn)
    expect(row.text.squish).to include("★ Ready")
    expect(row.text).not_to include(notice)
  end

  it "shows the spinner again as soon as Make pack is clicked" do
    out_of_service_when { |name| name == "image" }
    click_and_drain

    post reading_group_chapter_pack_path(mia, chapter)

    expect(row.text).to include("Making your pack…")
    expect(row.text).not_to include(notice)
  end

  it "stops when the pictures can't be drawn, and draws only those later" do
    out_of_service_when { |name| name == "image" && Sheet.pending.none? }
    click_and_drain

    expect(pack_for(chapter).pictures).to all(be_pending)
    expect(row.text).to include(notice)

    out_of_service_when { false }
    expect { click_and_drain }.to change { @fake_ai.image_prompts.size }.by(4)
    expect(row.text).to include("Ready")
  end

  it "stops at once when Claude is out of service, for the chapter and for a section" do
    out_of_service_when { |name| name == "peter_pan_chapter_1" }
    click_and_drain
    expect(@fake_ai.calls).to eq(1)
    expect(row.text).to include(notice)

    out_of_service_when { |name| name == "peter_pan_chapter_2_play" }
    click_and_drain
    expect(@fake_ai.section_prompts("play").size).to eq(1)
    expect(pack_for(chapter).pack_sections.find_by!(key: "play")).to be_pending
    expect(row.text).to include(notice)
  end

  it "offers Make pack, not a spinner, when the job can't be queued after an outage, and queues one on the next click" do
    out_of_service_when { |name| name == "image" }
    click_and_drain
    allow(MakePackJob).to receive(:perform_later).and_raise(SolidQueue::Job::EnqueueError, "the queue is down")
    expect { post reading_group_chapter_pack_path(mia, chapter) }.to raise_error(SolidQueue::Job::EnqueueError)
    expect(row.text).to include("Make pack")

    allow(MakePackJob).to receive(:perform_later).and_call_original
    2.times { post reading_group_chapter_pack_path(mia, chapter) }
    expect(enqueued_jobs.pluck("job_class")).to eq([ "MakePackJob" ])
  end

  it "tells the open page once" do
    out_of_service_when { |name| name == "image" }

    click_and_drain

    sent = broadcasts(mia.to_gid_param)
    expect(sent.count { |message| message.include?(notice) }).to eq(1)
    expect(sent.last).to include(notice)
  end

  it "turns the open page to Ready when work already running finishes the pack for a group" do
    made = make_pack(mia, chapter)
    made.pictures.first.update!(status: :pending)
    made.keep_working!
    made.stop_for_outage!

    expect { EnsurePictureJob.perform_now(made.id, made.pictures.first.position) }
      .to have_broadcasted_to(mia.to_gid_param).from_channel(Turbo::StreamsChannel).with { |data| expect(data).to include("Ready") }
  end

  it "leaves another chapter's pack alone when it already has its sheets" do
    first = ChapterPack.for(book.chapters.first, "4_5")
    first.update!(scene_plan: { "scenes" => [] })
    out_of_service_when { |name| name == "image" }

    click_and_drain

    expect(first.reload).not_to be_out_of_service
    expect(row.text).to include(notice)
  end

  it "leaves the packs of another age range and another book alone" do
    older = ChapterPack.for(chapter, "8_10")
    elsewhere = ChapterPack.for(create_book(uploader: alex, title: "Other").chapters.first, "4_5")
    [ older, elsewhere ].each(&:keep_working!)
    out_of_service_when { |name| name == "image" }

    click_and_drain

    expect([ older, elsewhere ].map { |pack| pack.reload.out_of_service_at }).to all(be_nil)
  end
end
