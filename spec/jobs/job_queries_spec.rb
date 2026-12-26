require "rails_helper"

RSpec.describe "Jobs run the same number of queries however many records they read" do
  include ActiveJob::TestHelper
  include ActionCable::TestHelper

  let(:book) { create_peter_pan }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let(:shelf) { book.uploader.shelve!(book) }
  let(:pack) { stored_pack(chapter) }

  before do
    book.chapters.where(position: ..2).update_all(analyzed_at: Time.current, analysis: { "subjects_present" => [] })
    add_group("Bedtime with Mia")
    add_subjects("wendy", "peter")
    pack
  end

  def add_group(name)
    shelf.reading_groups.create!(name: name, age_range: "4_5")
  end

  def add_subjects(*keys)
    keys.each do |key|
      subject = book.subjects.create!(key: key, name: key.capitalize, kind: "character", first_chapter: book.chapters.first)
      look = subject.looks.create!(from_chapter: book.chapters.first, design_card: {})
      sheet = look.sheets.create!(age_range: "4_5", status: "drawn")
      sheet.image.attach(io: StringIO.new("sheet"), filename: "#{key}.png", content_type: "image/png")
    end

    present = chapter.reload.analysis["subjects_present"]
    chapter.update!(analysis: { "subjects_present" => present + keys })
  end

  def add_scenes
    scenes = pack.scene_plan["scenes"]
    extra = [ 7, 8 ].map { |position| scenes.first.merge("position" => position) }
    pack.update!(scene_plan: pack.scene_plan.merge("scenes" => scenes + extra))
    extra.each { |scene| pack.picture_for(scene.merge("kind" => "scene")).drawn! }
  end

  def add_earlier_chapters
    chapter.update_columns(position: 9)
    book.chapters.find_by!(position: 3).update_columns(position: 10)

    (2..8).each do |position|
      book.chapters.create!(position: position, title: "Chapter #{position}", text: "They flew on.", analyzed_at: Time.current, analysis: { "summary" => "They flew." })
    end
  end

  def add_groups
    %w[ Leo Sam Ana ].each { |name| add_group(name) }
  end

  def wait_for_the_pack
    pack.pictures.first.update!(status: "pending")
    -> { expect(Packs::Make.call(ChapterPack.find(pack.id))).to eq(:waiting) }
  end

  it "checks a pack being made, with more characters" do
    expect_same_queries("Packs::Make", wait_for_the_pack) { add_subjects("nana", "john", "michael", "hook") }
  end

  it "checks a pack being made, with more pictures" do
    expect_same_queries("Packs::Make", wait_for_the_pack) { add_scenes }
  end

  it "checks a pack being made, with more sections" do
    pack.update!(requested_sections: %w[ play ])

    expect_same_queries("Packs::Make", wait_for_the_pack) { pack.update!(requested_sections: ActivitySection.keys) }
  end

  it "checks a pack being made, with more chapters before it" do
    expect_same_queries("Packs::Make", wait_for_the_pack) { add_earlier_chapters }
  end

  it "looks for a chapter's missing sheets, with more characters" do
    expect_same_queries("EnsureChapterSheetsJob", -> { EnsureChapterSheetsJob.perform_now(chapter.id, "4_5") }) { add_subjects("nana", "john", "michael") }
  end

  it "asks for a picture, with more characters in it" do
    draw = lambda do
      Packs::DrawPicture.new(ChapterPack.find(pack.id), 1).reply
      expect(@fake_ai.image_references.last.size).to eq(chapter.reload.analysis["subjects_present"].size)
    end

    show_everyone

    expect_same_queries("Packs::DrawPicture", draw) do
      add_subjects("nana", "john", "michael")
      show_everyone
    end
  end

  def show_everyone
    plan = pack.scene_plan
    plan["scenes"].first["subject_keys"] = chapter.reload.analysis["subjects_present"]
    pack.update!(scene_plan: plan)
  end

  it "finds the packs a failed sheet stops, with more packs of the same book" do
    look = Look.includes(:subject).first
    find = -> { expect(ChapterPack.waiting_for_sheet(look, "4_5")).to be_empty }
    ChapterPack.for(book.chapters.first, "4_5").keep_working!

    expect_same_queries("ChapterPack.waiting_for_sheet", find) do
      add_earlier_chapters
      book.chapters.where.not(id: chapter.id).find_each { |other| ChapterPack.for(other, "4_5").keep_working! }
    end
  end

  it "updates a chapter's row live, for more groups" do
    expect_same_queries("Packs::Broadcast.call", -> { Packs::Broadcast.call(ChapterPack.find(pack.id)) }) { add_groups }
  end

  def add_later_chapters
    (4..9).each { |position| book.chapters.create!(position: position, title: "Chapter #{position}", text: "They flew on.") }
  end

  def record_made
    -> do
      pack.reload.update_columns(made_at: nil)
      Packs::ChapterLocks.record_made(ChapterPack.find(pack.id))
    end
  end

  it "records a pack as made and sends the opened row, for more groups" do
    expect_same_queries("Packs::ChapterLocks.record_made", record_made) { add_groups }
    expect(broadcasts(ReadingGroup.last.to_gid_param).last).to include("Make pack")
  end

  it "records a pack as made, with more chapters and made packs" do
    expect_same_queries("Packs::ChapterLocks.record_made", record_made) do
      add_later_chapters
      mark_made(book.chapters.find_by!(position: 5))
    end
  end

  def being_made
    pack.update!(scene_plan: nil, requested_sections: ActivitySection.keys)
    pack.keep_working!
    Sheet.first.update!(status: "pending")
  end

  it "updates the row of a chapter being made live, for more groups" do
    being_made
    watching = -> { Packs::Broadcast.call(ChapterPack.find(pack.id)) }

    expect_same_queries("Packs::Broadcast.call", watching) { add_groups }
    expect(broadcasts(ReadingGroup.last.to_gid_param).last).to include("aria-current")
  end

  it "updates the row of a stopped chapter live, for more groups" do
    being_made
    pack.stop_for_outage!("writing_out_of_credit")

    expect_same_queries("Packs::Broadcast.call", -> { Packs::Broadcast.call(ChapterPack.find(pack.id)) }) { add_groups }
    expect(broadcasts(ReadingGroup.last.to_gid_param).last).to include("writing model has run out of credit")
  end

  it "looks for a new step while a pack waits, with more groups" do
    being_made
    looking = -> { Packs::Progress.new(ChapterPack.find(pack.id), 1).announce }

    expect_same_queries("Packs::Progress#announce", looking) { add_groups }
  end

  it "works out the step of a chapter being made, with more characters" do
    being_made
    look = -> { expect(Packs::Steps.current([ chapter.reload ], "4_5")).to eq(chapter.id => 1) }

    expect_same_queries("Packs::Steps.current", look) { add_subjects("nana", "john", "michael") }
  end

  it "updates a picture's card live, for more groups" do
    expect_same_queries("Packs::Broadcast.picture", -> { Packs::Broadcast.picture(Picture.find(pack.pictures.first.id)) }) { add_groups }
  end
end
