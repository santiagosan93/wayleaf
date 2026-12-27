require "rails_helper"

RSpec.describe "Two chapters without a made pack are open at a time", type: :request do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers
  include Turbo::Broadcastable::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:shelf) { alex.shelve!(book) }
  let!(:mia) { add_group("Bedtime with Mia") }
  let(:fake_ai) { @fake_ai }

  let(:long_book) { create_book(uploader: alex, title: "Seven chapters", gutenberg_id: 55, chapter_titles: %w[ One Two Three Four Five Six Seven ]) }
  let(:long_group) { alex.shelve!(long_book).reading_groups.create!(name: "Long reads", age_range: "4_5") }

  before { get "/auth/google_oauth2/callback" }

  def add_group(name, age_range: "4_5", sections: ActivitySection.keys)
    shelf.reading_groups.create!(name: name, age_range: age_range, sections: sections)
  end

  def chapter(number, of: book)
    of.chapters.find_by!(position: number)
  end

  def label_of(row)
    return "Make pack" if row.at_css("button")

    [ "Ready", "Locked", "Making", "can't be made" ].find { |label| row.text.include?(label) }
  end

  def offered(group)
    get reading_group_path(group)
    response.parsed_body.css("li[id^=chapter_]").map { |row| label_of(row) }
  end

  def click(number, group: mia, of: book)
    post reading_group_chapter_pack_path(group, chapter(number, of: of))
  end

  def finish(number, of: book, age_range: "4_5")
    stored_pack(chapter(number, of: of), age_range: age_range).record_made!
  end

  def sign_in_as_sam
    sam = create_grown_up(name: "Sam Lee", email: "sam@example.com", google_uid: "test-uid-sam@example.com")
    delete sign_out_path
    mock_google_sign_in(name: sam.name, email: sam.email)
    get "/auth/google_oauth2/callback"
    sam
  end

  it "opens chapters 1 and 2 of a new book and locks the rest, saying why" do
    expect(offered(long_group)).to eq([ "Make pack", "Make pack" ] + [ "Locked" ] * 5)

    locked = response.parsed_body.at_css("#chapter_#{chapter(3, of: long_book).id}")
    expect(locked.text.squish).to include("Locked Opens as earlier packs are made")
    expect(locked.css("[aria-hidden]")).to be_empty
  end

  it "gives a page catching up the chapter list alone, as it stands now" do
    finish(1, of: long_book)

    get reading_group_chapter_list_path(long_group)

    expect(response.parsed_body.css("[data-stream-catch-up-target=list]").size).to eq(1)
    expect(response.parsed_body.css("li[id^=chapter_]").map { |row| label_of(row) }).to eq([ "Ready", "Make pack", "Make pack" ] + [ "Locked" ] * 4)
    expect(response.body).not_to include("<html", "What goes in a pack</h2>")
  end

  it "opens chapter 3 once the pack of chapter 1 is made" do
    mia.update!(sections: [])
    expect(offered(mia)).to eq([ "Make pack", "Make pack", "Locked" ])

    drain_jobs { click(1) }

    expect(offered(mia)).to eq([ "Ready", "Make pack", "Make pack" ])
    expect(pack_for(chapter(1))).to be_made
  end

  it "opens chapter 3 and leaves chapter 1 open when chapter 2 is made first" do
    drain_jobs { click(2) }

    expect(offered(mia)).to eq([ "Make pack", "Ready", "Make pack" ])
  end

  it "moves the two open chapters along as packs are made" do
    finish(1, of: long_book)
    expect(offered(long_group)).to eq([ "Ready", "Make pack", "Make pack" ] + [ "Locked" ] * 4)

    finish(3, of: long_book)
    expect(offered(long_group)).to eq([ "Ready", "Make pack", "Ready", "Make pack" ] + [ "Locked" ] * 3)
  end

  it "keeps the first time a pack was made" do
    make_pack(mia, chapter(2))
    first = pack_for(chapter(2)).made_at

    travel(1.hour) do
      drain_jobs { MakePackJob.perform_later(pack_for(chapter(2)).id) }
    end

    expect(first).to be_present
    expect(pack_for(chapter(2)).made_at).to eq(first)
  end

  describe "a pack that didn't finish" do
    def expect_nothing_opened
      expect(ChapterPack.made).to be_empty
      expect(offered(mia).last).to eq("Locked")
    end

    it "opens nothing after an outage" do
      fake_ai.on_ask { |name| raise Ai::OutOfService, "Google returned 402" if name == "image" }

      drain_jobs { click(2) }

      expect(pack_for(chapter(2))).to be_out_of_service
      expect_nothing_opened
    end

    it "opens nothing after the provider keeps failing" do
      allow(fake_ai).to receive(:text).and_raise(Ai::Error, "Anthropic failed")

      drain_jobs { click(2) }

      expect(offered(mia)).to eq([ "Make pack", "Make pack", "Locked" ])
      expect_nothing_opened
    end

    it "opens nothing when the pack job gives up waiting" do
      stub_const("MakePackJob::MOST_POLLS", 0)

      perform_enqueued_jobs(only: MakePackJob) { click(2) }

      expect_nothing_opened
    end

    it "opens nothing after a refusal" do
      allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
        args[:prompt].include?("=== CHAPTER 2") ? Ai::Reply.new(content: nil, usage: {}) : original.call(**args)
      end

      drain_jobs { click(2) }

      expect(ChapterPack.count).to eq(0)
      expect(offered(mia)).to eq([ "Make pack", "can't be made", "can't be made" ])
    end
  end

  [ [ EnsureSectionJob, EnsurePictureJob ], [ EnsurePictureJob, EnsureSectionJob ] ].each do |first, last|
    it "records a pack as made when #{last.name} lands its last piece after the pack job gave up, and opens the next chapter" do
      pack = pack_left_by_its_job(chapter(2))

      perform_enqueued_jobs(only: first)
      expect(pack.reload).not_to be_made
      perform_enqueued_jobs(only: last)

      expect(pack.reload).to be_made
      expect(targets(mia).last).to eq("chapter_#{chapter(3).id}")
      expect(offered(mia)).to eq([ "Make pack", "Ready", "Make pack" ])
    end
  end

  def pack_left_by_its_job(record)
    pack = ChapterPack.for(record, "4_5")
    pack.request_sections!(mia.sections)
    perform_enqueued_jobs(only: EnsureSheetJob) { MakePackJob.perform_now(pack.id) }
    MakePackJob.perform_now(pack.id)
    pack
  end

  def targets(group)
    capture_turbo_stream_broadcasts(group).map { |stream| stream["target"] }.uniq
  end

  describe "a POST to a locked chapter" do
    it "writes nothing, queues nothing and says why" do
      click(3)

      expect(response).to redirect_to(reading_group_path(mia))
      follow_redirect!
      expect(response.body).to include("Chapter III is locked. It opens as earlier packs are made.")
      expect(ChapterPack.count).to eq(0)
      expect(enqueued_jobs).to be_empty
      expect(fake_ai.calls).to eq(0)
    end

    it "adds no sections to a pack left unfinished there" do
      pack = ChapterPack.for(chapter(3), "4_5")
      pack.request_sections!([ "play" ])

      expect { click(3) }.not_to change { pack.reload.attributes }

      expect(enqueued_jobs).to be_empty
    end
  end

  { "a Gutenberg book" => { gutenberg_id: 77 }, "an uploaded book made public" => { public: true } }.each do |kind, shared|
    it "shows another family the made packs of #{kind} as ready, and opens their next two" do
      story = create_book(uploader: alex, title: "Shared story", chapter_titles: %w[ One Two Three Four Five Six Seven ], **shared)
      alex.shelve!(story)
      (1..5).each { |number| finish(number, of: story) }
      sam = sign_in_as_sam
      post grown_up_books_path, params: { book_id: story.id }
      sams = sam.grown_up_books.find_by!(book: story).reading_groups.create!(name: "Sam's", age_range: "4_5")

      expect(offered(sams)).to eq([ "Ready" ] * 5 + [ "Make pack", "Make pack" ])
      expect(fake_ai.calls).to eq(0)
    end
  end

  it "starts another age range at chapters 1 and 2" do
    (1..3).each { |number| finish(number, of: long_book) }
    older = alex.shelve!(long_book).reading_groups.create!(name: "Older", age_range: "8_10")

    expect(offered(older)).to eq([ "Make pack", "Make pack" ] + [ "Locked" ] * 5)
  end

  describe "a chapter whose pack was made" do
    before do
      (1..3).each do |number|
        pack = stored_pack(chapter(number, of: long_book), sections: [ "play" ])
        pack.record_made!
        pack.stop_working!
      end
    end

    it "stays open while another section is made" do
      long_group.update!(sections: %w[ play making ])
      expect(offered(long_group).first(3)).to eq([ "Make pack" ] * 3)

      expect { click(3, group: long_group, of: long_book) }.to have_enqueued_job(MakePackJob).once

      expect(offered(long_group)).to eq([ "Make pack", "Make pack", "Making", "Make pack", "Make pack", "Locked", "Locked" ])
      expect(pack_for(chapter(3, of: long_book))).to be_made
    end

    it "stays open while a refused picture is tried again" do
      long_group.update!(sections: [ "play" ])
      pack = pack_for(chapter(3, of: long_book))
      picture = pack.pictures.first
      picture.update!(status: :refused)

      post reading_group_picture_retry_path(long_group, picture), as: :turbo_stream
      perform_enqueued_jobs(only: RetryPictureJob)

      expect(picture.reload).to be_drawn
      expect(pack.reload).to be_made
      expect(offered(long_group)).to eq([ "Ready" ] * 3 + [ "Make pack", "Make pack", "Locked", "Locked" ])
    end
  end

  describe "telling the open pages" do
    let!(:sams) { create_grown_up(email: "sam@example.com").shelve!(book).reading_groups.create!(name: "Sam's", age_range: "4_5") }
    let!(:older) { add_group("Older", age_range: "8_10") }
    let!(:other_book) { alex.shelve!(long_book).reading_groups.create!(name: "Other book", age_range: "4_5") }

    def rows_of(group, number)
      sent = capture_turbo_stream_broadcasts(group).select { |stream| stream["target"] == "chapter_#{chapter(number).id}" }
      sent.map { |stream| label_of(stream) }
    end

    it "sends the finished row and the newly opened one to every group of the book and age range, across accounts" do
      mia.update!(sections: [])

      make_pack(mia, chapter(1))

      [ mia, sams ].each do |group|
        expect(targets(group)).to contain_exactly("chapter_#{chapter(1).id}", "chapter_#{chapter(3).id}")
        expect(rows_of(group, 3)).to eq([ "Make pack" ])
      end

      expect(targets(older)).to be_empty
      expect(targets(other_book)).to be_empty
    end

    it "sends only its own row when a pack made before gets another section" do
      mia.update!(sections: [])
      make_pack(mia, chapter(2))
      ActionCable.server.pubsub.clear

      make_pack(sams, chapter(2))

      expect(targets(mia)).to eq([ "chapter_#{chapter(2).id}" ])
    end
  end

  describe "the hint above the chapters" do
    let(:hint) { "Two chapters are open at a time, and the next one opens once a pack is made." }

    def box(group)
      get reading_group_path(group)
      response.parsed_body.at_css("p.bg-soft.text-accent").text.squish
    end

    it "says two chapters are open at a time while one is locked" do
      expect(box(long_group)).to include(hint)
    end

    it "leaves that out for a book of two chapters" do
      short = create_book(uploader: alex, title: "Short", chapter_titles: [ "One", "Two" ])
      group = alex.shelve!(short).reading_groups.create!(name: "Short reads", age_range: "4_5")

      expect(offered(group)).to eq([ "Make pack", "Make pack" ])
      expect(box(group)).not_to include(hint)
    end

    it "leaves that out once every chapter is made" do
      (1..7).each { |number| finish(number, of: long_book) }

      expect(offered(long_group)).to eq([ "Ready" ] * 7)
      expect(box(long_group)).not_to include(hint)
    end
  end
end
