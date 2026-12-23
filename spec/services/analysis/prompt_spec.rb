require "rails_helper"

RSpec.describe Analysis::Prompt do
  let(:book) { create_book(uploader: create_grown_up, title: "Peter Pan", gutenberg_id: 16, chapter_titles: [ "Chapter I", "Chapter II" ]) }
  let(:prompt) { described_class.new(book.chapters.first).to_s }

  it "asks for a design that shows only what the book has shown so far" do
    expect(prompt).to include("describes only what the book has shown by the end of THIS chapter")
  end

  it "asks for a subject met in disguise to be designed as it appears in this chapter" do
    expect(prompt).to include("first met in disguise").and include("designed exactly as it appears in THIS chapter")
  end

  it "forbids text on any subject's design, and so on every place and object sheet" do
    expect(prompt).to include("never includes text")
    sheet_prompt = Sheets::Prompt.new(Look.new(subject: Subject.new(kind: "object", name: "Lamp", book: book), design_card: {}), "4_5").to_s
    expect(sheet_prompt).to include("no label, caption, sign or writing")
  end
end
