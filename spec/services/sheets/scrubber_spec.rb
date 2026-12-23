require "rails_helper"

RSpec.describe Sheets::Scrubber do
  it "swaps the title and every subject name, and first names too, for neutral labels" do
    book = create_book(uploader: create_grown_up, title: "Peter Pan", gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II" ])
    EnsureChapterAnalysedJob.perform_now(book.chapters.second.id)

    text = described_class.new(book).call("Reference sheet for Peter Pan. Wendy Darling meets Peter Pan; Wendy waves. Nana barks in The Nursery.")

    expect(text).to eq("Reference sheet for a classic children's story. character 1 meets character 3; character 1 waves. character 2 barks in place 1.")
  end
end
