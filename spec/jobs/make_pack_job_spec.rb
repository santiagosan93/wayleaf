require "rails_helper"

RSpec.describe MakePackJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:book) { create_peter_pan }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let(:group) { book.uploader.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5") }
  let(:fake_ai) { @fake_ai }

  def pack
    pack_for(chapter)
  end

  it "analyses the chapters, draws the sheets, plans the scenes, draws the pictures and writes every chosen section" do
    made = make_pack(group, chapter)

    expect(book.chapters.first(2).map { |each| each.reload.analyzed_at }).to all(be_present)
    expect(Sheet.all).to all(be_drawn)
    expect(made.scene_plan["scenes"].size).to eq(3)
    expect(made.pictures.map(&:position)).to eq([ 1, 2, 3, 4 ])
    expect(made.pictures.map(&:kind)).to eq(%w[ scene scene scene coloring ])
    expect(made.pictures).to all(be_drawn)
    expect(made.pictures).to all(satisfy { |picture| picture.image.attached? })
    expect(made.pack_sections.map(&:key)).to match_array(ActivitySection.keys)
    expect(made.pack_sections).to all(be_written)
    expect(made).to be_ready_for(group.sections)
  end

  it "draws the sheets before the pictures, and gives each picture the sheets of the subjects it shows" do
    make_pack(group, chapter)

    first_scene = fake_ai.image_prompts.index { |prompt| prompt.include?("One picture from a children's story") }
    expect(fake_ai.image_prompts.first(first_scene).size).to eq(3)
    expect(fake_ai.image_prompts.first(first_scene)).to all(include("Reference sheet").or(include("Character reference sheet")))

    references = fake_ai.image_references.drop(first_scene)
    expect(references.map(&:size)).to eq([ 3, 2, 2, 2 ])
    expect(references.flatten).to all(have_attributes(bytes: FakeAi::PNG))
    expect(fake_ai.image_prompts[first_scene]).to include("The attached reference images show, in order: Wendy Darling, The Nursery, Peter Pan")
  end

  it "keeps only subjects present in the chapter in each scene, and drops a scene that shows none" do
    make_pack(group, chapter)

    scenes = pack.scene_plan["scenes"]
    expect(scenes.map { |scene| scene["subject_keys"] }).to eq([ %w[ wendy nursery peter_pan ], %w[ peter_pan nursery ], %w[ wendy peter_pan ] ])
    expect(scenes.last["names"]).to eq([ "Wendy Darling", "Peter Pan" ])
  end

  it "marks the first scenes as opening pictures and plans a coloring page with the names to print" do
    make_pack(group, chapter)

    expect(pack.scene_plan["scenes"].map { |scene| scene["opening"] }).to eq([ true, true, false ])
    expect(pack.scene_plan["coloring"]).to include("position" => 4, "subject_keys" => %w[ peter_pan wendy ], "names" => [ "Peter Pan", "Wendy Darling" ])
  end

  %w[ 8_10 11_13 ].each do |age_range|
    it "plans no coloring page for #{age_range}" do
      older = book.uploader.shelve!(book).reading_groups.create!(name: "Saturdays", age_range: age_range)

      made = make_pack(older, chapter)

      expect(made.scene_plan).not_to have_key("coloring")
      expect(made.pictures.map(&:kind)).to all(eq("scene"))
      expect(fake_ai.text_schemas.find { |schema| schema[:properties].key?(:scenes) }[:properties]).not_to have_key(:coloring)
    end
  end

  it "draws each picture in the age range's style and forbids text" do
    make_pack(group, chapter)

    scene = fake_ai.image_prompts.find { |prompt| prompt.include?("One picture from a children's story") }
    coloring = fake_ai.image_prompts.find { |prompt| prompt.include?("A coloring page") }
    expect(scene).to include("Picture-book style for children aged 4 to 5").and include("No text, letters, words, names")
    expect(coloring).to include("black line art").and include("Draw no text at all, not even names")
  end

  it "writes only the activities that suit the age range, and drops any the registry does not know" do
    make_pack(group, chapter)

    keys = pack.pack_sections.flat_map { |section| section.activities.pluck("key") }
    expect(keys).not_to include("word_to_listen_for", "quiz_time", "sound_effects")
    expect(keys - Activity.keys).to be_empty
    expect(keys).to include("picture_walk", "last_time_on", "listen_for_cues", "pause_and_predict")
  end

  it "keeps a cue word only when the chapter's text has it" do
    make_pack(group, chapter)

    activities = pack.pack_sections.find_by!(key: "during_reading").activities.index_by { |activity| activity["key"] }
    expect(activities["listen_for_cues"]["cue_words"]).to eq(%w[ window shadow ])
    expect(activities["action_moves"]["cue_words"]).to eq([ "fly" ])
    expect(activities).not_to have_key("sound_effects")
  end

  it "keeps a cue word whatever quote marks and dashes Claude used, and stores it as the chapter writes it" do
    chapter.update!(text: "#{PackHelpers::CHAPTER_TWO_TEXT}\n“Wendy’s mother saw Peter’s shadow—fly!” said Nana.")

    fake_ai.amend_text_replies do |_number, content|
      cues = Array(content["activities"]).find { |activity| activity["key"] == "listen_for_cues" }
      cues["cue_words"] = [ "Peter's", "\"Wendy's", "shadow-fly!", "window", "peter’s" ] if cues
      content
    end

    make_pack(group, chapter)

    activities = pack.pack_sections.find_by!(key: "during_reading").activities.index_by { |activity| activity["key"] }
    expect(activities["listen_for_cues"]["cue_words"]).to eq([ "Peter’s", "“Wendy’s", "shadow—fly!", "window" ])
  end

  it "asks again, and does not refuse the section, when no activity in Claude's reply survives the checks" do
    spoiled = false

    fake_ai.amend_text_replies do |_number, content|
      cues = Array(content["activities"]).find { |activity| activity["key"] == "listen_for_cues" }
      next content if spoiled || cues.nil?

      spoiled = true
      { "activities" => [ cues.merge("cue_words" => [ "unicorn" ]) ] }
    end

    made = make_pack(group, chapter)

    expect(fake_ai.text_prompts.count { |prompt| prompt.include?("=== SECTION during_reading") }).to eq(2)
    expect(made.pack_sections.find_by!(key: "during_reading")).to be_written
    expect(made).to be_ready_for(group.sections)
  end

  it "refuses a section after three replies with nothing usable, finishes the pack, and asks no more on a later click" do
    fake_ai.amend_text_replies do |_number, content|
      cues = Array(content["activities"]).find { |activity| activity["key"] == "listen_for_cues" }
      cues ? { "activities" => [ cues.merge("cue_words" => [ "unicorn" ]) ] } : content
    end

    made = make_pack(group, chapter)

    expect(fake_ai.text_prompts.count { |prompt| prompt.include?("=== SECTION during_reading") }).to eq(3)
    expect(made.pack_sections.find_by!(key: "during_reading")).to be_refused
    expect(made).to be_ready_for(group.sections)

    travel_to(InFlight::IN_FLIGHT_FOR.from_now + 1.minute) { make_pack(group, chapter) }

    expect(fake_ai.text_prompts.count { |prompt| prompt.include?("=== SECTION during_reading") }).to eq(3)
  end

  it "leaves a picture and a section pending through a provider outage, and makes them on a later click" do
    stub_const("MakePackJob::MOST_POLLS", 2)
    outage = true

    allow(fake_ai).to receive(:image).and_wrap_original do |original, **args|
      raise Ai::Unavailable, "Google returned 429" if outage && args[:prompt].include?("for his shadow")

      original.call(**args)
    end

    allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
      raise Ai::Unavailable, "Anthropic failed: Anthropic::Errors::RateLimitError" if outage && args[:prompt].include?("=== SECTION play")

      original.call(**args)
    end

    made = make_pack(group, chapter)

    expect(made.pictures.find_by!(position: 2)).to be_pending
    expect(made.pack_sections.find_by!(key: "play")).to be_pending
    expect(Packs::Status.for(group)[chapter.id]).to eq(:missing)

    outage = false
    made = travel_to(InFlight::IN_FLIGHT_FOR.from_now + 1.minute) { make_pack(group, chapter) }

    expect(made.pictures.find_by!(position: 2)).to be_drawn
    expect(made.pack_sections.find_by!(key: "play")).to be_written
    expect(made).to be_ready_for(group.sections)
  end

  it "refuses, without asking, a section whose attempts ran out while it was still pending" do
    section = make_pack(group, chapter).pack_sections.find_by!(key: "play")
    section.update!(status: :pending, attempts: InFlight::MOST_ATTEMPTS)
    calls = fake_ai.calls

    made = travel_to(InFlight::IN_FLIGHT_FOR.from_now + 1.minute) { make_pack(group, chapter) }

    expect(fake_ai.calls).to eq(calls)
    expect(section.reload).to be_refused
    expect(made).to be_ready_for(group.sections)
  end

  it "points the picture walk at opening pictures only and scene cards at scenes only" do
    make_pack(group, chapter)

    before = pack.pack_sections.find_by!(key: "before_reading").activities.index_by { |activity| activity["key"] }
    during = pack.pack_sections.find_by!(key: "during_reading").activities.index_by { |activity| activity["key"] }
    expect(before["picture_walk"]["picture_positions"]).to eq([ 1 ])
    expect(during["hold_up_the_scene_card"]["picture_positions"]).to eq([ 1, 2, 3 ])
  end

  it "stores who each part is for and the text" do
    make_pack(group, chapter)

    meet = pack.pack_sections.find_by!(key: "before_reading").activities.find { |activity| activity["key"] == "meet_the_new_character" }
    expect(meet["parts"]).to eq([ { "audience" => "grown_up", "text" => "Show the card. Ask: what do you think this boy likes to do?" }, { "audience" => "kids", "text" => "Peter" } ])
    expect(meet["types"]).to eq([ "W" ])
  end

  it "offers and stores Meet the new character in a chapter where a character first appears" do
    made = make_pack(group, chapter)

    expect(fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION before_reading") }).to include("- meet_the_new_character:")
    expect(made.pack_sections.find_by!(key: "before_reading").activities.pluck("key")).to include("meet_the_new_character")
  end

  it "neither offers nor stores Meet the new character in a chapter where no character first appears" do
    fake_ai.amend_text_replies { |number, content| number == 2 && content.key?("new_subjects") ? content.merge("new_subjects" => []) : content }

    made = make_pack(group, chapter)

    expect(fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION before_reading") }).not_to include("meet_the_new_character")
    expect(made.pack_sections.find_by!(key: "before_reading").activities.pluck("key")).not_to include("meet_the_new_character")
  end

  it "shows Claude only the text up to this chapter and only subjects known by then" do
    EnsureChapterAnalysedJob.perform_now(book.chapters.third.id)

    make_pack(group, chapter)

    prompts = fake_ai.text_prompts.select { |prompt| prompt.include?("=== SECTION") || prompt.include?("Subjects in this chapter") }
    expect(prompts.size).to eq(7)
    expect(prompts.join).not_to include("Captain Hook", "=== CHAPTER 3")
    expect(fake_ai.image_prompts.join).not_to include("Hook")
  end

  it "asks for the playful, never-homework rules, and for the activities of its section only" do
    make_pack(group, chapter)

    making = fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION making") }
    expect(making).to include("Playful, never homework").and include("- draw_what_happens_next:").and include("- puppet_or_mask:")
    expect(making).not_to include("- charades:", "- comic_strip:")
  end

  it "gives 'Last time on' the earlier chapters' summaries" do
    make_pack(group, chapter)

    before = fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION before_reading") }
    expect(before).to include("Chapter 1: Wendy, John and Michael live in a nursery")
  end

  it "leaves 'Last time on' out of the first chapter" do
    first = book.chapters.find_by!(position: 1)

    allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
      next original.call(**args) unless args[:prompt].include?("=== SECTION")

      fake_ai.text_prompts << args[:prompt]
      Ai::Reply.new(content: { "activities" => [ { "key" => "picture_walk", "parts" => [ { "audience" => "grown_up", "text" => "Look." } ], "picture_positions" => [ 1 ], "cue_words" => [], "points" => 0 } ] }, usage: {})
    end

    make_pack(group, first)

    before = fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION before_reading") }
    expect(before).not_to include("last_time_on")
  end

  it "makes no calls and enqueues nothing when it runs again" do
    made = make_pack(group, chapter)
    calls = fake_ai.calls

    expect { described_class.perform_now(made.id, group.sections) }.not_to have_enqueued_job
    expect(fake_ai.calls).to eq(calls)
    expect(ChapterPack.count).to eq(1)
    expect(Picture.count).to eq(4)
  end

  it "retries a refused picture once without names, then counts the pack as finished" do
    fake_ai.refuse_images_when { |prompt| prompt.include?("for his shadow") }

    made = make_pack(group, chapter)

    refused = made.pictures.find_by!(position: 2)
    expect(refused).to be_refused
    expect(refused.image).not_to be_attached
    expect(made.pictures.where.not(position: 2)).to all(be_drawn)
    expect(made).to be_ready_for(group.sections)
    retries = fake_ai.image_prompts.select { |prompt| prompt.include?("for his shadow") }
    expect(retries.size).to eq(2)
    expect(retries.last).not_to include("Peter")
    expect(retries.last).to include("character 3")
  end

  it "makes only the missing section for a second group that chose another one" do
    first = book.uploader.shelve!(book).reading_groups.create!(name: "Bedtime", age_range: "4_5", sections: ActivitySection.keys - [ "play" ])
    make_pack(first, chapter)
    calls_before = fake_ai.calls

    second = book.uploader.shelve!(book).reading_groups.create!(name: "Saturdays", age_range: "4_5")
    expect(pack).not_to be_ready_for(second.sections)

    make_pack(second, chapter)

    expect(fake_ai.calls - calls_before).to eq(1)
    expect(fake_ai.text_prompts.last).to include("=== SECTION play")
    expect(pack.pack_sections.count).to eq(6)
  end

  it "plans no pictures and finishes when Claude refuses the scene plan" do
    allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
      args[:schema][:properties].key?(:scenes) ? Ai::Reply.new(content: nil, usage: {}) : original.call(**args)
    end

    made = make_pack(group, chapter)

    expect(made.planned_pictures).to be_empty
    expect(made.pictures).to be_empty
    expect(made).to be_ready_for(group.sections)
    expect(made.pack_sections.find_by!(key: "before_reading").activities.pluck("key")).not_to include("picture_walk")
    expect(fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION before_reading") }).not_to include("picture_walk")
    expect(fake_ai.text_prompts.find { |prompt| prompt.include?("=== SECTION during_reading") }).not_to include("hold_up_the_scene_card")
  end

  it "marks a section Claude refuses as refused and still finishes" do
    allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
      args[:prompt].include?("=== SECTION play") ? Ai::Reply.new(content: nil, usage: {}) : original.call(**args)
    end

    made = make_pack(group, chapter)

    expect(made.pack_sections.find_by!(key: "play")).to be_refused
    expect(made).to be_ready_for(group.sections)
  end

  context "when Claude refuses a chapter" do
    before do
      allow(fake_ai).to receive(:text).and_wrap_original do |original, **args|
        args[:prompt].include?("=== CHAPTER 2") ? Ai::Reply.new(content: nil, usage: {}) : original.call(**args)
      end
    end

    it "makes no pack, no sheets and no pictures, and Packs::Status calls the chapter unavailable" do
      pack = ChapterPack.for(chapter, "4_5")

      drain_jobs { described_class.perform_later(pack.id, group.sections) }

      expect(ChapterPack.count).to eq(0)
      expect(Sheet.count).to eq(0)
      expect(fake_ai.image_prompts).to be_empty
      expect(Packs::Status.for(group)[chapter.id]).to eq(:unavailable)
    end
  end

  context "when the provider keeps failing" do
    it "stops after three attempts and lets the chapter show Make pack again" do
      allow(fake_ai).to receive(:text).and_raise(Ai::Error, "Anthropic failed")
      pack = ChapterPack.for(chapter, "4_5")
      pack.keep_working!
      expect(Packs::Status.for(group)[chapter.id]).to eq(:making)

      drain_jobs { described_class.perform_later(pack.id, group.sections) }

      expect(fake_ai).to have_received(:text).exactly(3).times
      expect(Packs::Status.for(group)[chapter.id]).to eq(:missing)
    end
  end

  it "keeps waiting while a sheet is still being drawn, without drawing it twice" do
    pack = ChapterPack.for(chapter, "4_5")

    described_class.perform_now(pack.id, group.sections)

    expect(enqueued_jobs.map { |job| job["job_class"] }.tally).to eq("EnsureSheetJob" => 3, "MakePackJob" => 1)
    expect(Sheet.pluck(:status).uniq).to eq([ "pending" ])
    expect(Packs::Status.for(group)[chapter.id]).to eq(:making)

    jobs_before = enqueued_jobs.size
    described_class.perform_now(pack.id, group.sections)

    expect(enqueued_jobs.map { |job| job["job_class"] }.tally.except("MakePackJob")).to eq("EnsureSheetJob" => 3)
    expect(enqueued_jobs.size).to eq(jobs_before + 1)
  end

  it "does nothing when the book was removed while the job was queued" do
    pack_id = ChapterPack.for(chapter, "4_5").id
    book.destroy!

    expect { described_class.perform_now(pack_id, ActivitySection.keys) }.not_to raise_error
    expect(fake_ai.calls).to eq(0)
  end

  describe "telling the open pages" do
    def row_stream(group)
      group.to_gid_param
    end

    let!(:other_family) { create_grown_up(email: "sam@example.com").shelve!(book).reading_groups.create!(name: "Sam's", age_range: "4_5") }
    let!(:older) { book.uploader.shelve!(book).reading_groups.create!(name: "Older", age_range: "8_10") }

    it "replaces the chapter row with Ready on the page of every group of the same book and age range" do
      expect { make_pack(group, chapter) }.to have_broadcasted_to(row_stream(other_family)).from_channel(Turbo::StreamsChannel).with { |data| expect(data).to include("Ready").and include(%(target="chapter_#{chapter.id}")) }
      expect { make_pack(group, chapter) }.to have_broadcasted_to(row_stream(group)).from_channel(Turbo::StreamsChannel)
    end

    it "does not touch the page of a group of another age range" do
      expect { make_pack(group, chapter) }.not_to have_broadcasted_to(row_stream(older)).from_channel(Turbo::StreamsChannel)
    end
  end
end
