require "rails_helper"

RSpec.describe ChapterPack do
  include ActiveSupport::Testing::TimeHelpers

  let(:book) { create_book(uploader: create_grown_up) }
  let(:chapter) { book.chapters.first }

  it "is born idle, so the first click can claim it" do
    pack = described_class.for(chapter, "4_5")

    expect(pack.state_for([])).to eq(:missing)
  end

  it "is one pack per chapter and age range" do
    expect(described_class.for(chapter, "4_5")).to eq(described_class.for(chapter, "4_5"))
    expect(described_class.for(chapter, "8_10")).not_to eq(described_class.for(chapter, "4_5"))
  end

  it "is making while it is being worked on, and ready once its parts are finished" do
    pack = described_class.for(chapter, "4_5")
    pack.keep_working!
    expect(pack.state_for([])).to eq(:making)

    pack.update!(scene_plan: { "scenes" => [ { "position" => 1, "moment" => "x", "subject_keys" => [ "a" ], "opening" => true } ] })
    expect(pack.state_for([])).to eq(:making)

    pack.picture_for(pack.planned_pictures.first).drawn!
    expect(pack.reload.state_for([])).to eq(:ready)
    expect(pack.state_for([ "play" ])).to eq(:missing)

    pack.request_sections!([ "play" ])
    expect(pack.state_for([ "play" ])).to eq(:making)

    pack.section_for("play").written!
    expect(pack.reload.state_for([ "play" ])).to eq(:ready)
  end

  it "counts a refused picture and a refused section as finished" do
    pack = described_class.for(chapter, "4_5")
    pack.update!(scene_plan: { "scenes" => [ { "position" => 1, "moment" => "x", "subject_keys" => [ "a" ], "opening" => true } ] })
    pack.picture_for(pack.planned_pictures.first).refused!
    pack.section_for("play").refused!

    expect(pack.reload).to be_ready_for([ "play" ])
  end

  it "falls back to Make pack when nobody has worked on it for a while" do
    pack = described_class.for(chapter, "4_5")
    pack.keep_working!

    travel_to((described_class::WORKING_FOR + 1.minute).from_now) { expect(pack.state_for([])).to eq(:missing) }
  end
end
