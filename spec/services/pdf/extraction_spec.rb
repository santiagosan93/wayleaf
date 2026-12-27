require "rails_helper"

RSpec.describe Pdf::Extraction do
  def lines(content)
    Pdf::ChildProcess.read(RawPdf.write(RawPdf.page_drawing("BT #{content} ET"))).pages.first.map(&:text)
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
end
