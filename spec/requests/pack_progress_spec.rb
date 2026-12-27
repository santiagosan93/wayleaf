require "rails_helper"

RSpec.describe "Seeing how far a pack has got" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers
  include Turbo::Broadcastable::TestHelper

  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let(:shelf) { alex.shelve!(book) }
  let!(:mia) { shelf.reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let(:fake_ai) { @fake_ai }
  let(:reading) { "Reading the chapter" }
  let(:drawing) { "Drawing the characters" }
  let(:planning) { "Planning the scenes" }
  let(:pictures) { "Drawing pictures and writing activities" }
  let(:steps) { [ reading, drawing, planning, pictures ] }
  let(:outage_notice) { "We had to stop making this pack." }

  before { get "/auth/google_oauth2/callback" }

  def add_group(name, age_range: "4_5", sections: ActivitySection.keys)
    shelf.reading_groups.create!(name: name, age_range: age_range, sections: sections)
  end

  def row(chapter_record = chapter, group: mia)
    get reading_group_path(group)
    response.parsed_body.at_css("#chapter_#{chapter_record.id}")
  end

  def read_aloud(item)
    copy = item.dup
    copy.css("[aria-hidden]").remove
    copy.text.squish
  end

  def listed(row)
    row.css("ol li").map { |item| read_aloud(item) }
  end

  def current_step(row)
    row.css("[aria-current=step]").map { |item| read_aloud(item) }.join(", ")
  end

  def click_make_pack(group = mia, chapter_record = chapter)
    post reading_group_chapter_pack_path(group, chapter_record)
  end

  def queued_pack_jobs
    enqueued_jobs.select { |job| PackHelpers::PACK_JOBS.map(&:name).include?(job["job_class"]) }
  end

  def run_queue
    100.times do
      break if queued_pack_jobs.empty?

      begin
        perform_enqueued_jobs(only: PackHelpers::PACK_JOBS)
      rescue Ai::Error
        next
      end
    end

    expect(queued_pack_jobs).to be_empty
  end

  def rows_sent(group = mia, chapter_record = chapter)
    capture_turbo_stream_broadcasts(group).filter_map { |stream| stream.at_css("#chapter_#{chapter_record.id}") }
  end

  def shown_in(sent)
    return current_step(sent) if sent.at_css("[aria-current=step]")
    return "Ready" if sent.text.include?("Ready")
    return "Stopped" if sent.text.include?(outage_notice)

    "Make pack"
  end

  def sent_to(group = mia, chapter_record = chapter)
    rows_sent(group, chapter_record).map { |sent| shown_in(sent) }
  end

  it "says how long a pack takes, in bold, in the box above the chapters" do
    get reading_group_path(mia)

    box = response.parsed_body.at_css("p.bg-soft.text-accent")
    expect(box.text.squish).to start_with("Start with chapter 1.")
    expect(box.at_css("strong").text.squish).to eq("A pack takes about 5 minutes to make. You can leave this page and come back.")
  end

  it "lists the four steps under a pack being made, with the spinner and no other live region" do
    making_pack(chapter)

    shown = row

    expect(listed(shown)).to eq(steps)
    expect(current_step(shown)).to eq(reading)
    expect(shown.css("[role=status]").map { |status| status.text.squish }).to eq([ "Making your pack…" ])
    expect(shown.css(".animate-spin").size).to eq(1)
    expect(shown.css("[aria-live]")).to be_empty
    expect(shown.at_css("ol").ancestors.map { |node| node["role"] }).not_to include("status")
  end

  it "ticks the finished steps in words a screen reader gets, and marks the current one" do
    making_pack(chapter)
    read_chapter(chapter, "wendy")
    draw_sheets(chapter)

    shown = row

    expect(listed(shown)).to eq([ "Done: #{reading}", "Done: #{drawing}", planning, pictures ])
    expect(current_step(shown)).to eq(planning)
    expect(shown.css("ol li [aria-hidden]").map { |mark| mark.text.squish }).to eq([ "✓", "✓", "3", "4" ])
  end

  it "shows each row being made its own step" do
    third = book.chapters.find_by!(position: 3)
    making_pack(chapter)
    read_chapter(chapter, "wendy")
    making_pack(third).update!(scene_plan: stored_scene_plan)

    expect(current_step(row)).to eq(drawing)
    expect(current_step(row(third))).to eq(pictures)
    expect(row(book.chapters.first).at_css("ol")).to be_nil
  end

  it "shows no steps on a chapter with no pack, a ready one, or one that can't be made" do
    expect(row.at_css("ol")).to be_nil

    make_pack(mia, chapter)
    expect(row.text).to include("Ready")
    expect(row.at_css("ol")).to be_nil

    chapter.update!(analysis_refused_at: Time.current)
    making_pack(book.chapters.find_by!(position: 3))
    expect(row(book.chapters.find_by!(position: 3)).text).to include("This chapter can't be made.")
    expect(row(book.chapters.find_by!(position: 3)).at_css("ol")).to be_nil
  end

  it "shows the outage message and no steps on a pack stopped for an outage" do
    making_pack(chapter).stop_for_outage!("out_of_service")

    expect(row.text).to include(outage_notice)
    expect(row.at_css("ol")).to be_nil
  end

  it "tells an open page each later step once, in order, then that the pack is ready" do
    click_make_pack
    expect(current_step(row)).to eq(reading)

    run_queue

    expect(sent_to).to eq([ drawing, planning, pictures, "Ready" ])
  end

  it "shows each step before the work of that step is asked for" do
    showing = []
    fake_ai.on_ask { |name| showing << [ name.delete_prefix("peter_pan_chapter_"), sent_to.last ] }


    click_make_pack
    run_queue

    expect(showing.uniq).to eq([
      [ "1", nil ], [ "2", nil ], [ "image", drawing ], [ "2_scenes", planning ], [ "image", pictures ],
      [ "2_before_reading", pictures ], [ "2_during_reading", pictures ], [ "2_after_reading", pictures ],
      [ "2_thinking_and_talking", pictures ], [ "2_making", pictures ], [ "2_play", pictures ]
    ])
  end

  it "shows planning the scenes before planning, when the last sheet lands while the job is still running" do
    showing = nil
    fake_ai.on_ask { |name| showing = sent_to.last if name == "peter_pan_chapter_2_scenes" }

    click_make_pack
    drain_jobs

    expect(showing).to eq(planning)
  end

  it "shows the same step to a page loaded at any moment" do
    seen = []
    fake_ai.on_ask { |_name| seen << current_step(row) }

    click_make_pack
    run_queue

    expect(seen.chunk_while { |a, b| a == b }.map(&:first)).to eq(steps)
  end

  it "still shows planning just before a plan that took 330 seconds ends, and a click then starts no second job" do
    shown = nil

    fake_ai.on_ask do |name|
      next unless name == "peter_pan_chapter_2_scenes"

      travel(330.seconds) do
        shown = shown_in(row)
        expect { click_make_pack }.not_to have_enqueued_job(MakePackJob)
      end
    end

    click_make_pack
    run_queue

    expect(shown).to eq(planning)
  end

  it "says nothing new while it waits on the same step" do
    stub_const("MakePackJob::MOST_POLLS", 4)
    fake_ai.on_ask { |name| raise Ai::Unavailable, "Google returned 429" if name == "image" }

    click_make_pack
    run_queue

    expect(performed_jobs.count { |job| job["job_class"] == "MakePackJob" }).to eq(5)
    expect(sent_to).to eq([ drawing, "Make pack" ])
  end

  it "tells both groups watching one pack the same steps" do
    leo = add_group("Saturdays with Leo")

    click_make_pack(mia)
    click_make_pack(leo)
    run_queue

    expect(sent_to(leo)).to eq(sent_to(mia)).and eq([ drawing, planning, pictures, "Ready" ])
  end

  it "tells a group of another age range its own steps, when the other group's job read the chapter" do
    older = add_group("Saturdays", age_range: "8_10")
    click_make_pack(mia)
    click_make_pack(older)

    run_queue

    expect(sent_to(older)).to eq([ drawing, planning, pictures, "Ready" ])
  end

  it "stops showing steps to a group that ticks a section the pack wasn't asked for, instead of leaving them on an old step" do
    mia.update!(sections: ActivitySection.keys - [ "play" ])
    fake_ai.on_ask { |name| mia.reload.update!(sections: ActivitySection.keys) if name == "image" }

    click_make_pack
    run_queue

    expect(sent_to.first).to eq(drawing)
    expect(sent_to.drop(1).uniq).to eq([ "Make pack" ])
    expect(sent_to.size).to be > 2
    expect(row.text).to include("Make pack")
  end

  it "shows step four to a group that only needs more sections of a pack already made" do
    mia.update!(sections: [ "before_reading" ])
    make_pack(mia, chapter)
    mia.update!(sections: ActivitySection.keys)
    clear_messages(mia.to_gid_param)

    click_make_pack

    expect(current_step(row)).to eq(pictures)
    run_queue
    expect(sent_to).to eq([ pictures, "Ready" ])
  end

  it "shows planning the scenes at once for a chapter with nothing to draw" do
    fake_ai.amend_text_replies do |_number, content|
      content.key?("subjects_present") ? content.merge("subjects_present" => [], "new_subjects" => [], "look_changes" => []) : content
    end

    click_make_pack
    run_queue

    expect(sent_to).to start_with(planning, pictures)
    expect(sent_to).not_to include(drawing)
  end

  {
    "the chapter is read" => ->(name) { name == "peter_pan_chapter_2" },
    "the characters are drawn" => ->(name) { name == "image" },
    "the scenes are planned" => ->(name) { name == "peter_pan_chapter_2_scenes" },
    "the pictures and activities are made" => ->(name) { name == "peter_pan_chapter_2_play" }
  }.each do |moment, hit|
    it "shows the outage message and no steps when the account fails as #{moment}" do
      fake_ai.on_ask { |name| raise Ai::OutOfService, "Google returned 402" if hit.call(name) }

      click_make_pack
      run_queue

      expect(sent_to.last).to eq("Stopped")
      expect(rows_sent.last.at_css("ol")).to be_nil
      expect(row.text).to include(outage_notice)
      expect(row.at_css("ol")).to be_nil
    end
  end

  it "ends on the outage message when the outage lands while a step is being sent" do
    stopped = false

    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to).and_wrap_original do |original, *streamables, **options|
      unless stopped
        stopped = true
        Packs::Outage.call(ChapterPack.where(chapter: chapter), Ai::OutOfService.new("402"))
      end

      original.call(*streamables, **options)
    end

    click_make_pack
    perform_enqueued_jobs(only: MakePackJob)

    expect(sent_to.last).to eq("Stopped")
  end

  it "makes the pack when telling an open page about a step fails" do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to).and_wrap_original do |original, *streamables, **options|
      raise "the cable is down" if options.dig(:locals, :state) == :making

      original.call(*streamables, **options)
    end

    click_make_pack
    run_queue

    expect(pack_for(chapter)).to be_ready_for(mia.sections)
    expect(sent_to).to eq([ "Ready" ])
  end

  it "stops quietly when an uploaded book is removed as a step is being sent" do
    book.update!(gutenberg_id: nil)
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to) { Book.find_by(id: book.id)&.destroy! }

    click_make_pack

    expect { run_queue }.not_to raise_error
    expect(ChapterPack.count).to eq(0)
    expect(fake_ai.image_prompts).to be_empty
  end

  it "makes the pack when the watching group is removed part way" do
    leo = add_group("Saturdays with Leo")
    fake_ai.on_ask { |name| ReadingGroup.find_by(id: mia.id)&.destroy! if name == "image" }

    click_make_pack(mia)
    run_queue

    expect(pack_for(chapter)).to be_ready_for(leo.sections)
  end
end
