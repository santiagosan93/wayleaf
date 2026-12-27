require "rails_helper"

RSpec.describe "Pages run the same number of queries however much they show", type: :request do
  let(:alex) { create_grown_up(google_uid: "test-uid-alex@example.com") }
  let(:book) { create_peter_pan(uploader: alex) }
  let(:shelf) { alex.shelve!(book) }
  let(:chapter) { book.chapters.find_by!(position: 2) }
  let!(:mia) { add_group("Bedtime with Mia") }

  before { get "/auth/google_oauth2/callback" }

  def add_group(name, sections: ActivitySection.keys)
    shelf.reading_groups.create!(name: name, age_range: "4_5", sections: sections)
  end

  def cover
    { io: StringIO.new(Vips::Image.black(4, 6).pngsave_buffer), filename: "cover.png", content_type: "image/png" }
  end

  def add_book(title, approved: true)
    added = create_book(uploader: alex, title: title, gutenberg_id: Book.maximum(:gutenberg_id).to_i + 1, approved: approved)
    added.cover.attach(cover)
    added
  end

  def shelve_more_books
    %w[ Second Third Fourth ].each { |title| alex.shelve!(add_book(title)) }
  end

  def add_more_fairy_books
    [ "Fairy two", "Fairy three" ].each { |title| add_book(title) }
  end

  def add_more_groups
    %w[ Leo Sam Ana ].each { |name| add_group(name) }
  end

  def add_chapters(to: book)
    (4..8).each { |position| to.chapters.create!(position: position, title: "Chapter #{position}", text: "Chapter #{position}\n\nThey flew on.") }
  end

  def add_pictures(pack)
    [ 7, 8 ].each do |position|
      picture = pack.pictures.create!(position: position, kind: "scene", status: "drawn", plan: { "names" => [ "Wendy" ] })
      picture.image.attach(cover)
    end
  end

  it "shows the library" do
    alex.shelve!(add_book("First"))

    expect_no_extra_queries("/") { shelve_more_books }
  end

  it "shows search results" do
    add_book("Fairy one")

    expect_no_extra_queries("/books/new?q=Fairy") { add_more_fairy_books }
  end

  it "shows a book's reading groups" do
    expect_no_extra_queries("/grown_up_books/#{shelf.id}") { add_more_groups }
  end

  it "shows the chapters to check" do
    unapproved = add_book("Unchecked", approved: false)
    alex.shelve!(unapproved)

    expect_no_extra_queries("/books/#{unapproved.id}/chapters") { add_chapters(to: unapproved) }
  end

  it "shows a group's chapters, with and without packs" do
    stored_pack(chapter)

    expect_no_extra_queries("/reading_groups/#{mia.id}") do
      add_chapters
      stored_pack(book.chapters.find_by!(position: 5))
      mark_made(book.chapters.find_by!(position: 6))
    end

    expect(response.parsed_body.css("li").text.scan("Locked").size).to eq(4)
  end

  it "catches up a group's chapter list" do
    stored_pack(chapter)

    expect_no_extra_queries("/reading_groups/#{mia.id}/chapter_list") do
      add_chapters
      stored_pack(book.chapters.find_by!(position: 5))
    end
  end

  def make_at_step(position, step)
    record = book.chapters.find_by!(position: position)
    pack = making_pack(record)
    read_chapter(record, "wendy_#{position}", "peter_#{position}") if step > 1
    draw_sheets(record) if step > 2
    pack.update!(scene_plan: stored_scene_plan) if step > 3
  end

  it "shows a group's chapters while several packs are being made" do
    add_chapters
    make_at_step(2, 2)

    expect_no_extra_queries("/reading_groups/#{mia.id}") do
      { 3 => 2, 4 => 1, 5 => 2, 6 => 3, 7 => 4, 8 => 3 }.each { |position, step| make_at_step(position, step) }
    end

    expect(response.parsed_body.css("[aria-current=step]").size).to eq(7)
  end

  def stop_at(position)
    record = book.chapters.find_by!(position: position)
    making_pack(record).stop_for_outage!("image_out_of_credit")
    mark_made(record)
  end

  it "shows a group's chapters with several packs stopped" do
    add_chapters
    stop_at(2)

    expect_no_extra_queries("/reading_groups/#{mia.id}") do
      (3..8).each { |position| stop_at(position) }
    end

    expect(response.body.scan("image model has run out of credit").size).to eq(7)
  end

  it "previews a pack" do
    pack = stored_pack(chapter)

    expect_no_extra_queries("/reading_groups/#{mia.id}/chapters/#{chapter.id}/pack") { add_pictures(pack) }
  end

  it "builds a pack's PDF" do
    pack = stored_pack(chapter)

    expect_no_extra_queries("/reading_groups/#{mia.id}/chapters/#{chapter.id}/pack/pdf") { add_pictures(pack) }
  end
end
