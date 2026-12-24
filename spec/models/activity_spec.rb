require "rails_helper"

RSpec.describe Activity do
  def keys_for(section, age_range, missing: [])
    available = described_class::ALL.flat_map(&:needs).index_with { |need| missing.exclude?(need) }
    described_class.for(section: section, age_range: age_range, available: available).map(&:key)
  end

  it "puts every activity in one of the six sections and at least one age range" do
    expect(described_class::ALL.map(&:section) - ActivitySection.keys).to be_empty
    expect(described_class::ALL.map(&:age_ranges).flatten - AgeRange.keys).to be_empty
    expect(described_class::ALL).to all(satisfy { |entry| entry.age_ranges.any? })
    expect(described_class.keys.uniq.size).to eq(described_class::ALL.size)
  end

  it "lists the activities of a section that suit an age range" do
    expect(keys_for("during_reading", "4_5")).to eq(%w[ listen_for_cues sound_effects action_moves hold_up_the_scene_card listening_bingo finish_the_line pause_and_predict ])
  end

  it "gives every section at least one activity at every age range" do
    ActivitySection.keys.product(AgeRange.keys).each do |section, age_range|
      expect(keys_for(section, age_range)).not_to be_empty
    end
  end

  it "leaves out Last time on in the first chapter, where nothing came before" do
    expect(keys_for("before_reading", "4_5", missing: %i[ earlier_chapter ])).to eq(%w[ picture_walk meet_the_new_character ])
    expect(keys_for("before_reading", "4_5")).to include("last_time_on")
  end

  it "offers Meet the new character only when a character first appears in the chapter" do
    expect(keys_for("before_reading", "6_7", missing: %i[ new_character ])).not_to include("meet_the_new_character")
    expect(keys_for("before_reading", "6_7")).to include("meet_the_new_character")
  end

  it "offers the picture walk only with an opening picture, and scene cards only with a scene" do
    expect(keys_for("before_reading", "4_5", missing: %i[ opening_picture ])).not_to include("picture_walk")
    expect(keys_for("during_reading", "4_5", missing: %i[ scene_picture ])).not_to include("hold_up_the_scene_card")
    expect(keys_for("after_reading", "4_5", missing: %i[ scene_picture ])).not_to include("scene_cards_in_order")
    expect(keys_for("after_reading", "4_5")).to include("scene_cards_in_order")
  end

  it "offers Guess now, check next chapter only when there is a next chapter" do
    expect(keys_for("thinking_and_talking", "8_10", missing: %i[ later_chapter ])).not_to include("guess_now_check_next_chapter")
    expect(keys_for("thinking_and_talking", "8_10")).to include("guess_now_check_next_chapter")
  end

  it "keeps the 11 to 13 range free of picture walk, scene cards and puppets" do
    suited = described_class::ALL.select { |entry| entry.suits?("11_13") }.map(&:key)

    expect(suited).not_to include("picture_walk", "scene_cards_in_order", "puppet_or_mask")
    expect(suited).to include("big_questions", "charades")
  end
end
