require "rails_helper"

RSpec.describe Packs::Pdf do
  let(:alex) { create_grown_up }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let(:group) { alex.shelve!(book).reading_groups.create!(name: "Bedtime with #{'M' * 40}", age_range: "4_5", score_mode: "team") }

  def required_strings(content)
    steps = content.sections.flat_map(&:steps)
    blocks = content.kid_sections.flat_map(&:blocks)

    [ content.title, content.subtitle, content.scoring.heading, content.scoring.text, content.scoring.tally ] +
      content.sections.map(&:label) + steps.map(&:label) + steps.flat_map(&:lines) + steps.flat_map(&:cue_words) +
      content.kid_sections.map(&:label) + blocks.flat_map(&:words) + blocks.flat_map(&:grid) + content.scenes.map { |scene| "Picture #{scene.number}" } +
      content.coloring.names
  end

  def rendered(paper, **options)
    content = Packs::Content.new(group, stored_pack(chapter, **options)).build
    [ content, described_class.render(content, paper) ]
  end

  %w[ a4 letter ].each do |paper|
    it "keeps every string of a full six-section pack on #{paper}" do
      content, result = rendered(paper)

      expect(content.sections.size).to eq(6)
      expect(body_text(result.data)).to include_wording(required_strings(content))
      expect(page_sizes(result.data)).to eq([ PdfHelpers::PAGE_SIZES.fetch(paper) ])
      expect(picture_count(result.data)).to eq(6)
    end

    it "carries long text onto a second grown-up page on #{paper} without losing any of it, and says so" do
      long = "Then ask the kids what they can see and let every one of them tell you in their own way. " * 6
      content, result = rendered(paper, long: long)

      expect(result.guide_pages).to be >= 2
      expect(pages_marked(result.data, "grown-up")).to eq(result.guide_pages)
      expect(body_text(result.data)).to include_wording(required_strings(content))
      expect(described_class.guide_pages(content, paper)).to eq(result.guide_pages)
    end
  end

  it "leaves a chapter's own heading alone and numbers a title without one" do
    stored_pack(chapter)
    content = -> { Packs::Content.new(group, pack_for(chapter)).build }

    expect(content.call.title).to eq("Chapter II")
    chapter.update!(title: "The Shadow")
    expect(content.call.title).to eq("Chapter 2: The Shadow")
  end

  it "draws each section rule and the scoring box inside the column its text is in" do
    _, result = rendered("a4", long: "Let every kid tell you what they see in their own words. " * 3)
    page = pdf_pages(result.data).first
    right_column = glyphs(page).select { |glyph| glyph.y > 50 }.map(&:x).select { |x| x > 300 }.min

    expect(rule_starts(page).uniq.size).to eq(2)
    expect(rule_starts(page).max).to be_within(2).of(right_column)
  end

  def rule_starts(page)
    page.raw_content.scan(/^(\d+\.?\d*) (\d+\.?\d*) m\n(\d+\.?\d*) \2 l$/).filter_map do |left, height, right|
      left.to_f if height.to_f.between?(45, 750) && right.to_f - left.to_f < 300
    end
  end

  it "marks every page for the grown-up or for the kids and puts the family notice on each" do
    _, result = rendered("a4")

    pdf_pages(result.data).each do |page|
      expect(page_text(page)).to include_wording("For family use only")
      expect(page_text(page)).to match(/Forthe(grown-up|kids)/)
    end
  end

  it "prints the names under the coloring page and nothing else beyond the mark and the notice" do
    content, result = rendered("a4")
    page = pdf_pages(result.data).find { |candidate| page_text(candidate).include?("MichaelDarling") && candidate.xobjects.any? }

    expect(content.coloring).to be_present
    expect(page_text(page).sub("Forthekids", "").sub(squash(Packs::Content::NOTICE), "")).to eq("NanaMichaelDarling")
  end

  it "keeps a word too long for the line" do
    word = "supercalifragilistic" * 15
    content, result = rendered("a4", long: word)

    expect(body_text(result.data)).to include_wording(word)
    expect(body_text(result.data)).to include_wording(required_strings(content))
  end

  it "prints accents and symbols the fonts have, marks the ones they lack, and names them" do
    _, result = rendered("a4", long: "Café naïve Zoë “quoted” — ★ → <b>bold</b> 中 😀")

    expect(body_text(result.data)).to include_wording("Café naïve Zoë “quoted” — ★ → <b>bold</b> ? ?")
    expect(result.replaced_characters).to contain_exactly("中", "😀")
  end

  it "says so for a picture it can't read" do
    pack = stored_pack(chapter)
    pack.pictures.first.image.attach(io: StringIO.new("not a picture"), filename: "1.png", content_type: "image/png")
    content = Packs::Content.new(group, pack.reload).build

    expect { described_class.render(content, "a4") }.to raise_error(Packs::Pdf::UnreadablePicture) { |error| expect(error.number).to eq(1) }
  end

  it "builds a full pack in under five seconds" do
    content = Packs::Content.new(group, stored_pack(chapter)).build
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    described_class.render(content, "a4")

    expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 5
  end
end
