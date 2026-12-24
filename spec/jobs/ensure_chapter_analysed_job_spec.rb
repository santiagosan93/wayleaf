require "rails_helper"

RSpec.describe EnsureChapterAnalysedJob do
  let(:book) { create_book(uploader: create_grown_up, gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II", "Chapter III" ]) }
  let(:fake_ai) { @fake_ai }

  it "analyses the earlier chapters first, in order" do
    described_class.perform_now(book.chapters.second.id)

    expect(fake_ai.text_prompts.size).to eq(2)
    expect(fake_ai.text_prompts.first).to include("=== CHAPTER 1")
    expect(fake_ai.text_prompts.second).to include("=== CHAPTER 2")
  end

  it "tells chapter 2 who chapter 1 already introduced" do
    described_class.perform_now(book.chapters.second.id)

    expect(fake_ai.text_prompts.second).to include("- wendy (character): Wendy Darling")
    expect(fake_ai.text_prompts.second).to include("Wendy, John and Michael live in a nursery")
  end

  it "offers look changes only once a subject is known" do
    described_class.perform_now(book.chapters.third.id)

    first, _second, third = fake_ai.text_schemas
    expect(first[:properties]).not_to have_key(:look_changes)
    expect(third[:required]).to include("look_changes")
  end

  it "ignores a look change for a subject nobody has met yet" do
    tinker_bell = { "key" => "tinker_bell", "design_card" => { "book_description" => "", "signature_colours" => "gold", "signature_detail" => "wings", "build" => "tiny" } }

    fake_ai.amend_text_replies do |number, content|
      number == 3 ? content.merge("look_changes" => content["look_changes"] + [ tinker_bell ]) : content
    end

    described_class.perform_now(book.chapters.third.id)

    expect(book.subjects.where(key: "tinker_bell")).to be_empty
    expect(book.subjects.find_by!(key: "wendy").looks.count).to eq(2)
  end

  it "stores the analysis on the chapter and the subjects and looks in the book" do
    described_class.perform_now(book.chapters.second.id)

    first, second = book.chapters.first(2).map(&:reload)
    expect(first.analyzed_at).to be_present
    expect(second.analysis["summary"]).to start_with("Peter Pan comes through")
    expect(book.subjects.order(:id).pluck(:key, :kind)).to eq([ [ "wendy", "character" ], [ "nana", "character" ], [ "nursery", "place" ], [ "peter_pan", "character" ] ])
    expect(book.subjects.find_by!(key: "peter_pan").first_chapter).to eq(second)
    expect(book.chapters.third.reload.analyzed_at).to be_nil
  end

  it "makes no calls the second time" do
    described_class.perform_now(book.chapters.second.id)
    expect { described_class.perform_now(book.chapters.second.id) }.not_to change { fake_ai.calls }
  end

  it "only analyses what is missing when a later chapter is asked for" do
    described_class.perform_now(book.chapters.second.id)
    described_class.perform_now(book.chapters.third.id)

    expect(fake_ai.text_prompts.size).to eq(3)
    expect(fake_ai.text_prompts.last).to include("=== CHAPTER 3")
  end

  it "gives a subject a second look from the chapter where it changes" do
    described_class.perform_now(book.chapters.third.id)

    wendy = book.subjects.find_by!(key: "wendy")
    expect(wendy.looks.map { |look| look.from_chapter.position }).to contain_exactly(1, 3)
    expect(wendy.looks.latest_by(book.chapters.second).first.design_card["signature_detail"]).to eq("a blue hair ribbon")
    expect(wendy.looks.latest_by(book.chapters.third).first.design_card["signature_detail"]).to eq("a leaf dress")
  end

  it "does not retry a refused chapter and returns :refused" do
    allow(fake_ai).to receive(:text).and_return(Ai::Reply.new(content: nil, usage: {}))

    expect(described_class.perform_now(book.chapters.second.id)).to eq(:refused)

    expect(book.chapters.first.reload.analysis_refused_at).to be_present
    expect(book.chapters.first.analysis).to be_nil
    expect(fake_ai).to have_received(:text).once
  end

  it "does nothing when the book was removed while the job was queued" do
    chapter_id = book.chapters.second.id
    book.destroy!

    expect { described_class.perform_now(chapter_id) }.not_to raise_error
    expect(fake_ai.calls).to eq(0)
  end
end
