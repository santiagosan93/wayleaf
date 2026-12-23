require "rails_helper"

RSpec.describe Activity do
  it "puts every activity in one of the six sections and at least one age range" do
    expect(described_class::ALL.map(&:section) - ActivitySection.keys).to be_empty
    expect(described_class::ALL.map(&:age_ranges).flatten - AgeRange.keys).to be_empty
    expect(described_class::ALL).to all(satisfy { |entry| entry.age_ranges.any? })
    expect(described_class.keys.uniq.size).to eq(described_class::ALL.size)
  end

  it "lists the activities of a section that suit an age range" do
    keys = described_class.for(section: "during_reading", age_range: "4_5", chapter_position: 2).map(&:key)

    expect(keys).to eq(%w[ listen_for_cues sound_effects action_moves hold_up_the_scene_card listening_bingo finish_the_line pause_and_predict ])
  end

  it "gives every section at least one activity at every age range" do
    ActivitySection.keys.product(AgeRange.keys).each do |section, age_range|
      expect(described_class.for(section: section, age_range: age_range, chapter_position: 1)).not_to be_empty
    end
  end

  it "leaves out Last time on in the first chapter, where nothing came before" do
    before = described_class.for(section: "before_reading", age_range: "4_5", chapter_position: 1).map(&:key)

    expect(before).to eq(%w[ picture_walk meet_the_new_character ])
    expect(described_class.for(section: "before_reading", age_range: "4_5", chapter_position: 2).map(&:key)).to include("last_time_on")
  end

  it "keeps the 11 to 13 range free of picture walk, scene cards and puppets" do
    suited = described_class::ALL.select { |entry| entry.suits?("11_13") }.map(&:key)

    expect(suited).not_to include("picture_walk", "scene_cards_in_order", "puppet_or_mask")
    expect(suited).to include("big_questions", "charades")
  end
end
