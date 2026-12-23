require "rails_helper"

RSpec.describe Sheets::Draw, "drawing the same sheet twice at once", :concurrent do
  let(:book) { create_book(uploader: create_grown_up, title: "Peter Pan", gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II" ]) }
  let(:fake_ai) { @fake_ai }

  before { EnsureChapterAnalysedJob.perform_now(book.chapters.second.id) }

  it "draws it once and fails neither job, even when one finds no sheet just before the other saves it" do
    look = book.subjects.find_by!(key: "peter_pan").looks.first
    draw = -> { described_class.call(Look.find(look.id), "4_5") }

    expect { pausing_after_read("sheets", 1, request: draw, meanwhile: draw) }.not_to raise_error
    expect(look.sheets.where(age_range: "4_5").count).to eq(1)
    expect(fake_ai.image_prompts.size).to eq(1)
  end

  it "draws it once and fails neither job when both start together" do
    look = book.subjects.find_by!(key: "peter_pan").looks.first
    draw = -> { described_class.call(Look.find(look.id), "4_5") }

    expect { concurrently(draw, draw) }.not_to raise_error
    expect(look.sheets.where(age_range: "4_5").count).to eq(1)
    expect(fake_ai.image_prompts.size).to eq(1)
  end
end
