require "rails_helper"

RSpec.describe Packs::Scoring do
  subject(:scoring) { described_class.new("Fly, fly, fly. The butterfly did not ‘fly away’.", "4_5") }

  def activity(points:, words: [], key: "listen_for_cues")
    { "key" => key, "points" => points, "cue_words" => words }
  end

  it "counts each time a cue word is read, as a whole word" do
    expect(scoring.available([ activity(points: 5, words: [ "fly" ]) ])).to eq(20)
  end

  it "counts a bingo line and an activity without cue words once" do
    activities = [ activity(points: 10, words: [ "fly" ], key: "listening_bingo"), activity(points: 5) ]

    expect(scoring.available(activities)).to eq(15)
  end

  %w[ word_of_the_chapter counting_a_word ].each do |key|
    it "counts #{key} once, however often its word is read" do
      expect(scoring.available([ activity(points: 5, words: [ "fly" ], key: key) ])).to eq(5)
    end
  end

  it "sets the team target from the age range's share, in steps of five" do
    expect(scoring.target([ activity(points: 5, words: [ "fly" ]) ])).to eq(10)
    expect(described_class.new("fly fly fly fly", "11_13").target([ activity(points: 5, words: [ "fly" ]) ])).to eq(15)
  end

  it "never asks for more than the chapter gives" do
    expect(scoring.target([ activity(points: 2) ])).to eq(2)
  end

  it "has no paragraph when nothing is scored" do
    expect(scoring.paragraph([ activity(points: 0) ], "team")).to be_nil
  end

  it "differs only between the two score modes" do
    activities = [ activity(points: 5, words: [ "fly" ]) ]

    expect(scoring.paragraph(activities, "team").heading).to eq("Scoring: one team, target 10 points")
    expect(scoring.paragraph(activities, "everyone").heading).to eq("Scoring: everyone for themselves")
  end
end
