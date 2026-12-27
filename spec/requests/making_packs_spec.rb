require "rails_helper"

RSpec.describe "Making a pack" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let(:fake_ai) { @fake_ai }

  before { get "/auth/google_oauth2/callback" }

  def page
    Nokogiri::HTML(response.body)
  end

  def row(chapter_record)
    page.at_css("#chapter_#{chapter_record.id}")
  end

  def open_group(group)
    get reading_group_path(group)
  end

  def click_make_pack(group, chapter_record = chapter)
    post reading_group_chapter_pack_path(group, chapter_record)
  end

  it "offers Make pack on the first two chapters and locks the third" do
    open_group(mia)

    book.chapters.first(2).each do |each|
      expect(row(each).css("button").map { |button| button.text.squish }).to eq([ "Make pack" ])
    end

    expect(row(book.chapters.third).css("button")).to be_empty
    expect(row(book.chapters.third).text).to include("Locked")

    expect(response.body).not_to include("isn't switched on yet")
  end

  it "offers Make pack again at once when the job can't be queued" do
    allow(MakePackJob).to receive(:perform_later).and_raise(SolidQueue::Job::EnqueueError, "the queue is down")
    expect { click_make_pack(mia) }.to raise_error(SolidQueue::Job::EnqueueError)

    open_group(mia)
    expect(row(chapter).text).to include("Make pack")

    allow(MakePackJob).to receive(:perform_later).and_call_original
    click_make_pack(mia)

    expect(enqueued_jobs.pluck("job_class")).to eq([ "MakePackJob" ])
  end

  it "shows a spinner while the pack is made, then the chapter as ready" do
    click_make_pack(mia)

    expect(response).to redirect_to(reading_group_path(mia))
    expect(enqueued_jobs.map { |job| job["job_class"] }).to eq([ "MakePackJob" ])
    follow_redirect!
    expect(row(chapter).text.squish).to include("Making your pack…")
    expect(row(chapter).css("button")).to be_empty

    drain_jobs { MakePackJob.perform_later(ChapterPack.last.id) }

    open_group(mia)
    expect(row(chapter).text.squish).to include("★ Ready")
    expect(row(chapter).css("button")).to be_empty
    expect(row(book.chapters.first).css("button").map(&:text).map(&:squish)).to eq([ "Make pack" ])
  end

  it "shows the chapter as ready at once to a second group of the same age range, with no new calls" do
    pack = make_pack(mia, chapter)
    expect(pack).to be_ready_for(mia.sections)
    calls = fake_ai.calls

    saturdays = alex.shelve!(book).reading_groups.create!(name: "Saturdays with Leo", age_range: "4_5")
    open_group(saturdays)

    expect(row(chapter).text.squish).to include("★ Ready")
    expect(row(chapter).css("button")).to be_empty
    expect(fake_ai.calls).to eq(calls)
    expect(enqueued_jobs.select { |job| job["job_class"] == "MakePackJob" }).to be_empty
  end

  it "shares the pack with another grown-up who has the same catalog book" do
    make_pack(mia, chapter)
    calls = fake_ai.calls

    sam = create_grown_up(name: "Sam Lee", email: "sam@example.com", google_uid: "test-uid-sam@example.com")
    sam_group = sam.shelve!(book).reading_groups.create!(name: "Sam's", age_range: "4_5")
    delete sign_out_path
    mock_google_sign_in(name: sam.name, email: sam.email)
    get "/auth/google_oauth2/callback"
    open_group(sam_group)

    expect(row(chapter).text.squish).to include("★ Ready")
    expect(fake_ai.calls).to eq(calls)
  end

  it "does not show the chapter as ready to a group of another age range" do
    make_pack(mia, chapter)

    older = alex.shelve!(book).reading_groups.create!(name: "Saturdays", age_range: "8_10")
    open_group(older)

    expect(row(chapter).css("button").map { |button| button.text.squish }).to eq([ "Make pack" ])
  end

  it "asks to make the pack again when the group has chosen a section the pack lacks, and makes only that one" do
    mia.update!(sections: ActivitySection.keys - [ "play" ])
    make_pack(mia, chapter)
    mia.update!(sections: ActivitySection.keys)
    calls = fake_ai.calls

    open_group(mia)
    expect(row(chapter).css("button").map { |button| button.text.squish }).to eq([ "Make pack" ])

    click_make_pack(mia)
    follow_redirect!
    expect(row(chapter).text.squish).to include("Making your pack…")
    drain_jobs { MakePackJob.perform_later(pack_for(chapter).id) }

    expect(fake_ai.calls - calls).to eq(1)
    open_group(mia)
    expect(row(chapter).text.squish).to include("★ Ready")
  end

  it "uses the sections the group has chosen at the moment of the click" do
    mia.update!(sections: %w[ before_reading making ])

    drain_jobs { click_make_pack(mia) }

    expect(pack_for(chapter).pack_sections.map(&:key)).to match_array(%w[ before_reading making ])
    expect(fake_ai.section_prompts.size).to eq(2)
  end

  it "shows ready with the pictures only when the group chose no sections" do
    mia.update!(sections: [])
    make_pack(mia, chapter)

    open_group(mia)

    expect(row(chapter).text.squish).to include("★ Ready")
    expect(pack_for(chapter).pack_sections).to be_empty
  end

  it "does nothing when the chapter is already being made" do
    click_make_pack(mia)
    click_make_pack(mia)

    expect(ChapterPack.count).to eq(1)
    expect(enqueued_jobs.select { |job| job["job_class"] == "MakePackJob" }.size).to eq(1)
  end

  it "offers Make pack to a second group while the first group's pack is being made, and makes its sections in the same job" do
    mia.update!(sections: [ "before_reading" ])
    leo = alex.shelve!(book).reading_groups.create!(name: "Saturdays with Leo", age_range: "4_5")
    offered = nil

    allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
      if FakeAi.section_of(args[:schema]) == "before_reading"
        open_group(leo)
        offered = row(chapter).css("button").map { |button| button.text.squish }
        click_make_pack(leo)
      end

      original.call(**args)
    end

    click_make_pack(mia)
    drain_jobs

    expect(offered).to eq([ "Make pack" ])
    expect(pack_for(chapter).pack_sections.map(&:key)).to match_array(ActivitySection.keys)
    expect(pack_for(chapter).pack_sections).to all(be_written)
    expect(performed_jobs.count { |job| job["job_class"] == "MakePackJob" && job["arguments"].size == 1 }).to eq(1)

    [ mia, leo ].each do |group|
      open_group(group)
      expect(row(chapter).text.squish).to include("★ Ready")
    end
  end

  it "does nothing when the chapter is already ready" do
    make_pack(mia, chapter)
    calls = fake_ai.calls

    click_make_pack(mia)

    expect(response).to redirect_to(reading_group_path(mia))
    expect(fake_ai.calls).to eq(calls)
    expect(enqueued_jobs.select { |job| job["job_class"] == "MakePackJob" }).to be_empty
  end

  it "shows Make pack again when the pack job stopped working on a pack long ago" do
    click_make_pack(mia)
    travel_to(ChapterPack::WORKING_FOR.from_now + 1.minute) { open_group(mia) }

    expect(row(chapter).css("button").map { |button| button.text.squish }).to eq([ "Make pack" ])
  end

  context "when Claude refused the chapter" do
    before { chapter.update!(analysis_refused_at: Time.current) }

    it "says the chapter and every later one can't be made, instead of a spinner or a button" do
      open_group(mia)

      expect(row(chapter).text.squish).to include("This chapter can't be made.")
      expect(row(book.chapters.third).text.squish).to include("This chapter can't be made.")
      expect(row(book.chapters.first).css("button").map { |button| button.text.squish }).to eq([ "Make pack" ])
      expect(row(chapter).css("button")).to be_empty
    end

    it "makes no pack and no calls when someone clicks anyway" do
      click_make_pack(mia)

      expect(response).to redirect_to(reading_group_path(mia))
      follow_redirect!
      expect(response.body).to include("#{chapter.title} can&#39;t be made.")
      expect(ChapterPack.count).to eq(0)
      expect(fake_ai.calls).to eq(0)
      expect(enqueued_jobs).to be_empty
    end
  end

  it "keeps another grown-up's group out of reach" do
    sam = create_grown_up(name: "Sam Lee", email: "sam@example.com", google_uid: "test-uid-sam@example.com")
    sams = sam.shelve!(book).reading_groups.create!(name: "Sam's", age_range: "4_5")

    click_make_pack(sams)

    expect(response).to redirect_to(root_path)
    expect(ChapterPack.count).to eq(0)
  end

  it "answers a chapter of another book with a notice on the group page" do
    elsewhere = create_book(uploader: alex, title: "Other", chapter_titles: [ "One" ])

    click_make_pack(mia, elsewhere.chapters.first)

    expect(response).to redirect_to(reading_group_path(mia))
    expect(ChapterPack.count).to eq(0)
  end

  it "lets the page listen for its own group's updates" do
    open_group(mia)

    expect(response.body).to include("turbo-cable-stream-source").and include(%(channel="Turbo::StreamsChannel"))
  end
end
