require "rails_helper"

RSpec.describe FrontOrBackMatter do
  def entry(title, length = 9_000)
    Chapter.new(title: title, text: "a" * length)
  end

  def crossed_out(*entries)
    described_class.among(entries).map(&:title)
  end

  [
    "Titlepage", "TITLE PAGE", "Contents", "Table of Contents", "LIST OF ILLUSTRATIONS", "Imprint", "Colophon", "Uncopyright",
    "Copyright Page", "Introduction", "AUTHOR’S NOTE", "NOTE ON THE TEXT", "WORKS BY J.R.R. TOLKIEN", "Acknowledgements",
    "About the Author", "THE FULL PROJECT GUTENBERG™ LICENSE", "Licence"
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
    chapters = [ entry("The Shadow"), entry("A Pause", 200), entry("Part Two", 8), entry("The Flight"), entry("The Lagoon") ]

    expect(crossed_out(*chapters)).to eq([ "Part Two" ])
  end

  it "crosses out a page with hardly any text, such as a part divider" do
    expect(crossed_out(entry("Part One", 8), entry("The Shadow"))).to eq([ "Part One" ])
  end

  it "keeps a numbered chapter however short it is" do
    expect(crossed_out(entry("Chapter XXIV Home Again", 40), entry("IV. The Flight", 40), entry("12", 40), entry("The Shadow"))).to be_empty
  end

  [ "Prologue", "Epilogue", "One", "Twenty-One", "Interlude" ].each do |title|
    it "keeps #{title} however short it is" do
      expect(crossed_out(entry(title, 40), entry("The Shadow"), entry("The Flight"))).to be_empty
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
    expect(crossed_out(entry("One", 10), entry("Two", 10))).to be_empty
  end

  it "leaves exactly the 17 chapters of Peter Pan" do
    entries = Epub::Reader.read(peter_pan_fixture).entries
    kept = entries - described_class.among(entries)

    expect(kept.size).to eq(17)
    expect(kept.map(&:title)).to all(start_with("Chapter "))
  end
end
