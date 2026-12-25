require "rails_helper"

RSpec.describe Packs::Steps do
  let(:book) { create_peter_pan }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:pack) { making_pack(chapter) }

  def label_for(chapter_record)
    described_class::ALL.fetch(described_class.of(chapter_record.reload, "4_5")).label
  end

  it "lists the four steps in order" do
    expect(described_class::ALL.map(&:label)).to eq([ "Reading the chapter", "Drawing the characters", "Planning the scenes", "Drawing pictures and writing activities" ])
  end

  it "is reading the chapter until this chapter has been read, however many earlier ones have" do
    read_chapter(book.chapters.first, "wendy")

    expect(label_for(chapter)).to eq("Reading the chapter")
  end

  it "is drawing the characters while a character has no sheet" do
    read_chapter(chapter, "wendy", "peter_pan")

    expect(label_for(chapter)).to eq("Drawing the characters")
  end

  it "is still drawing the characters while one sheet of several is pending" do
    read_chapter(chapter, "wendy", "peter_pan")
    draw_sheets(chapter)
    Sheet.first.update!(status: "pending")

    expect(label_for(chapter)).to eq("Drawing the characters")
  end

  it "does not count a sheet drawn for another age range" do
    read_chapter(chapter, "wendy")
    draw_sheets(chapter, age_range: "8_10")

    expect(label_for(chapter)).to eq("Drawing the characters")
  end

  it "is planning the scenes once every sheet is drawn or refused" do
    read_chapter(chapter, "wendy", "peter_pan")
    draw_sheets(chapter)
    Sheet.first.update!(status: "refused")

    expect(label_for(chapter)).to eq("Planning the scenes")
  end

  it "goes straight to planning the scenes when the chapter has nothing to draw" do
    read_chapter(chapter)

    expect(label_for(chapter)).to eq("Planning the scenes")
  end

  it "is drawing pictures and writing activities once the scenes are planned" do
    read_chapter(chapter, "wendy")
    pack.update!(scene_plan: stored_scene_plan)

    expect(label_for(chapter)).to eq("Drawing pictures and writing activities")
  end

  it "gives each of several chapters its own step, for one age range" do
    third = book.chapters.find_by!(position: 3)
    first = book.chapters.first
    read_chapter(first, "wendy")
    draw_sheets(first)
    read_chapter(chapter, "wendy", "peter_pan")
    making_pack(third, age_range: "8_10").update!(scene_plan: stored_scene_plan)

    numbers = described_class.current([ first.reload, chapter.reload, third.reload ], "4_5")

    expect(numbers).to eq(first.id => 2, chapter.id => 1, third.id => 0)
  end
end
