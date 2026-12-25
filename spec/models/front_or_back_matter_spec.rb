require "rails_helper"

RSpec.describe FrontOrBackMatter do
  def entry(title, length = 9_000)
    Chapter.new(title: title, text: "a" * length)
  end

  def page(title, text = title)
    Chapter.new(title: title, text: text)
  end

  def crossed_out(*entries)
    described_class.among(entries, author: "J. M. Barrie").map(&:title)
  end

  [
    "Titlepage", "TITLE PAGE", "Contents", "Table of Contents", "LIST OF ILLUSTRATIONS", "Imprint", "Colophon", "Uncopyright",
    "Copyright Page", "Introduction", "AUTHOR’S NOTE", "NOTE ON THE TEXT", "WORKS BY J.R.R. TOLKIEN", "Acknowledgements",
    "About the Author", "THE FULL PROJECT GUTENBERG™ LICENSE", "The Project Gutenberg-tm License", "Licence"
  ].each do |title|
    it "crosses out #{title}" do
      expect(crossed_out(entry(title, 2_000), entry("Chapter I. The Start"), entry("Chapter II. The Middle"))).to eq([ title ])
    end
  end

  [ "Prologue", "Epilogue", "The Shadow", "Contents of the Old Sea Chest", "Introduction to a Pirate", "I: Peter Breaks Through" ].each do |title|
    it "keeps #{title}" do
      expect(crossed_out(entry(title), entry("Chapter I. The Start"))).to be_empty
    end
  end

  it "crosses out the licence even when it is longer than a chapter" do
    expect(crossed_out(entry("Chapter 1"), entry("THE FULL PROJECT GUTENBERG™ LICENSE", 16_000))).to eq([ "THE FULL PROJECT GUTENBERG™ LICENSE" ])
  end

  it "crosses out a short Project Gutenberg title page, and keeps one as long as a chapter" do
    title = "The Project Gutenberg eBook of The Secret Garden"

    expect(crossed_out(entry(title, 400), entry("Chapter 1"), entry("Chapter 2"))).to eq([ title ])
    expect(crossed_out(entry(title), entry("Chapter 2"), entry("Chapter 3"))).to be_empty
  end

  it "keeps a chapter as long as the others with licence in its title" do
    expect(crossed_out(entry("Chapter 1"), entry("Licence to Fly"), entry("The Project Gutenberg eBook of The Licence"))).to be_empty
  end

  it "keeps a short chapter with a name and no number at either end of the book" do
    expect(crossed_out(entry("Home", 300), entry("The Shadow"), entry("The Flight"))).to be_empty
    expect(crossed_out(entry("The Shadow"), entry("The Flight"), entry("Home", 300))).to be_empty
  end

  it "keeps a short last part that has a story" do
    expect(crossed_out(entry("Part One"), entry("Part Two"), entry("Part Three", 300))).to be_empty
  end

  it "crosses out a title page that names the book's author, and keeps a page by anyone else" do
    chapters = [ entry("Chapter 1"), entry("Chapter 2") ]

    expect(crossed_out(page("[PETER AND WENDY]", "[PETER AND WENDY]\n\nby J. M. Barrie\n\nMade in 1991."), *chapters)).to eq([ "[PETER AND WENDY]" ])
    expect(crossed_out(page("Home", "Home\n\nby Moonlight they flew."), *chapters)).to be_empty
  end

  it "keeps a title page as long as a chapter, and any byline when the book has no author" do
    text = "Peter Pan\n\nby J. M. Barrie\n\n"

    expect(crossed_out(page("Peter Pan", text + "a" * 9_000), entry("Chapter 2"), entry("Chapter 3"))).to be_empty
    expect(described_class.among([ page("Home", "Home\n\nby the sea"), entry("The Shadow"), entry("The Flight") ], author: nil)).to be_empty
  end

  it "crosses out a page at the edge that holds only its own title" do
    expect(crossed_out(page("Peter Pan", "PETER PAN"), entry("The Shadow"), entry("The Flight"))).to eq([ "Peter Pan" ])
  end

  it "keeps a front page as long as a chapter, because it may hold one the contents list left out" do
    expect(crossed_out(entry("Cover"), entry("Chapter 2"))).to be_empty
    expect(crossed_out(entry("Title Page"), entry("Contents", 0), entry("Chapter 1", 0), entry("Chapter 2"))).not_to include("Title Page")
  end

  it "keeps a front page that holds a short chapter past an empty contents page" do
    expect(crossed_out(entry("Title Page", 3_000), entry("Contents", 0), entry("Chapter 1", 0), entry("Chapter 2"), entry("Chapter 3"))).to eq([ "Contents" ])
  end

  [ "Letter", "Capítulo" ].each do |word|
    it "keeps a short #{word} 1 and #{word} 2" do
      expect(crossed_out(entry("#{word} 1", 300), entry("#{word} 2", 300), entry("#{word} 3"), entry("#{word} 4"), entry("#{word} 5"))).to be_empty
    end
  end

  it "keeps a short unnumbered chapter in the middle of the book, and crosses out a part divider there" do
    chapters = [ entry("The Shadow"), entry("A Pause", 200), page("Part Two"), entry("The Flight"), entry("The Lagoon") ]

    expect(crossed_out(*chapters)).to eq([ "Part Two" ])
  end

  it "crosses out a part divider" do
    expect(crossed_out(page("Part One"), entry("The Shadow"))).to eq([ "Part One" ])
  end

  it "keeps a numbered chapter even when it holds only its title" do
    expect(crossed_out(page("Chapter XXIV Home Again"), page("IV. The Flight"), page("12"), entry("The Shadow"))).to be_empty
  end

  [ "Prologue", "Epilogue", "One", "Twenty-One", "Interlude" ].each do |title|
    it "keeps #{title} even when it holds only its title" do
      expect(crossed_out(page(title), entry("The Shadow"), entry("The Flight"))).to be_empty
    end
  end

  it "keeps short stories in a book of short stories" do
    expect(crossed_out(entry("Contents", 200), entry("The Fox and the Grapes", 350), entry("The Hare", 700), entry("The Crow", 600))).to eq([ "Contents" ])
  end

  it "keeps an entry that holds the text of the empty chapter after it" do
    expect(crossed_out(entry("Title Page"), entry("Chapter 1", 0), entry("Chapter 2"))).to be_empty
    expect(crossed_out(entry("Part One"), entry("The Shadow", 0), entry("The Flight"))).to be_empty
  end

  it "crosses out an empty title page, and front matter followed by empty front matter" do
    chapters = Array.new(4) { |index| entry("Chapter #{index + 1}") }

    expect(crossed_out(entry("Titlepage", 0), entry("Contents", 300), entry("Imprint", 0), *chapters)).to eq([ "Titlepage", "Contents", "Imprint" ])
  end

  it "crosses out nothing when it would cross out everything" do
    expect(crossed_out(page("Part One"), page("Part Two"))).to be_empty
  end

  it "leaves exactly the 17 chapters of Peter Pan" do
    book = Epub::Reader.read(peter_pan_fixture)
    kept = book.entries - described_class.among(book.entries, author: book.author)

    expect(kept.size).to eq(17)
    expect(kept.map(&:title)).to all(start_with("Chapter "))
  end
end
