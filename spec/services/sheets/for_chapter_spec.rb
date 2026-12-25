require "rails_helper"

RSpec.describe Sheets::ForChapter do
  let(:book) { create_book(uploader: create_grown_up, gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II", "Chapter III" ]) }

  before { EnsureChapterAnalysedJob.perform_now(book.chapters.third.id) }

  def keys_for(chapter)
    described_class.looks(chapter).map { |look| look.subject.key }
  end

  it "returns a look for each subject present in the chapter, old or new" do
    expect(keys_for(book.chapters.third)).to match_array(%w[ wendy peter_pan captain_hook ])
  end

  it "leaves out a subject introduced earlier that does not appear in the chapter" do
    expect(keys_for(book.chapters.first)).to match_array(%w[ wendy nana nursery ])
    expect(keys_for(book.chapters.third)).not_to include("nana", "nursery")
  end

  it "returns the look that holds at the chapter" do
    wendy_look = described_class.looks(book.chapters.third).find { |look| look.subject.key == "wendy" }

    expect(wendy_look.from_chapter).to eq(book.chapters.third)
  end

  it "answers for several chapters at once, each with its own subjects and the look that holds there" do
    looks = described_class.looks_by_chapter([ book.chapters.first, book.chapters.third ])

    expect(looks.fetch(book.chapters.first.id).map { |look| look.subject.key }).to match_array(%w[ wendy nana nursery ])
    expect(looks.fetch(book.chapters.third.id).map { |look| look.subject.key }).to match_array(%w[ wendy peter_pan captain_hook ])

    wendy_looks = looks.values.map do |each|
      each.find { |look| look.subject.key == "wendy" }
    end

    expect(wendy_looks.map { |look| look.from_chapter.position }).to eq([ 1, 3 ])
  end

  it "counts a subject the chapter introduces or changes as present even when the list omits it" do
    chapter = book.chapters.third
    chapter.update!(analysis: chapter.analysis.merge("subjects_present" => []))

    expect(keys_for(chapter)).to match_array(%w[ wendy captain_hook ])
  end

  it "ignores keys that are not subjects of the book" do
    chapter = book.chapters.third
    chapter.update!(analysis: chapter.analysis.merge("subjects_present" => [ "peter_pan", "nobody" ]))

    expect(keys_for(chapter)).to match_array(%w[ wendy peter_pan captain_hook ])
  end

  it "falls back to the new and changed subjects for a chapter analysed before the list existed" do
    chapter = book.chapters.third
    chapter.update!(analysis: chapter.analysis.except("subjects_present"))

    expect(keys_for(chapter)).to match_array(%w[ wendy captain_hook ])
  end

  it "requires the list in the analysis schema" do
    schema = Analysis::Schema.chapter(%w[ wendy ])
    expect(schema[:required]).to include("subjects_present")
    expect(schema[:properties][:subjects_present][:items]).to eq(type: "string")
  end

  it "asks Claude for the list and no longer tells it to reuse known keys in new_subjects" do
    prompt = Analysis::Prompt.new(book.chapters.third).to_s

    expect(prompt).to include("subjects_present")
    expect(prompt).not_to include("reuse the known key")
  end
end
