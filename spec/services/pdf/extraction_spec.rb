require "rails_helper"

RSpec.describe Pdf::Extraction do
  def pages(content)
    Pdf::ChildProcess.read(RawPdf.write(RawPdf.page_drawing("BT #{content} ET"))).pages
  end

  def lines(content)
    pages(content).first.map(&:text)
  end

  describe "telling words apart in a PDF that stores no spaces" do
    def set_apart(gap, *words, font: "/F1 12 Tf 40 500 Td")
      lines("#{font} [#{words.map { |word| "(#{word})" }.join(" -#{gap} ")}] TJ")
    end

    it "keeps the words apart however small the gap between them" do
      gaps = [ 160, 180, 200, 280 ]

      expect(gaps.map { |gap| set_apart(gap, "They", "walked", "to", "a", "mill") }).to all(eq([ "They walked to a mill" ]))
    end

    it "keeps kerned letters together" do
      expect(lines("/F1 12 Tf 40 500 Td [(A) 80 (V) -60 (AT) -100 (AR and T) 110 (o) -90 (m)] TJ")).to eq([ "AVATAR and Tom" ])
    end

    it "keeps the letters of a letter-spaced heading together and its words apart" do
      spacings = [ 1, 3, 5, 7 ]
      headings = spacings.map { |points| set_apart(280, "CHAPTER", "VII", font: "/F1 18 Tf #{points} Tc 40 500 Td") }

      expect(headings).to all(eq([ "CHAPTER VII" ]))
    end

    it "keeps a short letter-spaced word whole on a line of its own" do
      expect([ "IV", "ONE" ].map { |word| lines("/F1 18 Tf 5 Tc 40 500 Td (#{word}) Tj") }).to eq([ [ "IV" ], [ "ONE" ] ])
    end

    it "keeps single letters set far apart as separate words" do
      expect(set_apart(900, "C", "G", "Am", "F")).to eq([ "C G Am F" ])
    end
  end

  describe "a dropped capital" do
    def dropped(capital, opening, covers: 3, indent: 0, padding: 2, at: 40)
      size = ((covers - 1) * 14 + 8) / 0.7
      width = Prawn::Document.new.width_of(capital, size: size)
      wrapped = [ opening, *Array.new(covers - 1) { |index| "wrapped line #{index + 2} goes on" } ]

      drawn = wrapped.each_with_index.map do |text, index|
        "/F1 11 Tf 1 0 0 1 #{at + width + padding + (index.zero? ? indent : 0)} #{500 - index * 14} Tm (#{text}) Tj"
      end

      [ "/F1 #{size} Tf 1 0 0 1 #{at} #{500 - (covers - 1) * 14} Tm (#{capital}) Tj", *drawn, "/F1 11 Tf 1 0 0 1 40 #{500 - covers * 14} Tm (and back at the margin.) Tj" ].join(" ")
    end

    def expected(opening, covers: 3)
      [ opening, *Array.new(covers - 1) { |index| "wrapped line #{index + 2} goes on" }, "and back at the margin." ]
    end

    it "opens the topmost line it stands beside, joined to its word" do
      depths = [ 2, 3, 4, 5 ]

      expect(depths.map { |covers| lines(dropped("A", "lice was beginning", covers: covers)) }).to eq(depths.map { |covers| expected("Alice was beginning", covers: covers) })
    end

    it "stays joined when the design leaves room beside it" do
      expect(lines(dropped("T", "here was a table", padding: 6))).to eq(expected("There was a table"))
    end

    it "stands as its own word when the first line starts a word's gap further in" do
      expect(lines(dropped("A", "dog barked", indent: 3.1))).to eq(expected("A dog barked"))
      expect(lines(dropped("I", " went home"))).to eq(expected("I went home"))
    end

    it "keeps its opening quote" do
      expect(lines(dropped('"W', "ho are you?"))).to eq(expected('"Who are you?'))
      expect(lines("#{dropped("W", "ho are you?")} /F1 11 Tf 1 0 0 1 36 500 Tm (\") Tj")).to eq(expected('"Who are you?'))
    end

    it "leaves the paragraph it opens in one piece" do
      text = Pdf::Body.new(pages(dropped("A", "lice was beginning"))).text(0..)

      expect(text).to eq("Alice was beginning wrapped line 2 goes on wrapped line 3 goes on and back at the margin.")
    end

    it "reads a capital raised above its line, and an exponent, as part of their own line" do
      expect(lines("/F1 30 Tf 1 0 0 1 40 500 Tm (A) Tj /F1 11 Tf 1 0 0 1 60.5 500 Tm (lice was beginning) Tj")).to eq([ "Alice was beginning" ])
      expect(lines("/F1 12 Tf 1 0 0 1 40 500 Tm (area X) Tj /F1 6 Tf 1 0 0 1 73.4 505 Tm (2) Tj /F1 12 Tf 1 0 0 1 80 500 Tm (feet) Tj")).to eq([ "area X2 feet" ])
    end
  end
end
