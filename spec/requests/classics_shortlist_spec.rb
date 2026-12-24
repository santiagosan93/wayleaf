require "rails_helper"

RSpec.describe "The classics shortlist", type: :request do
  def add_classics(gutenberg_ids, uploader)
    gutenberg_ids.each do |gutenberg_id|
      book = create_book(uploader: uploader, title: "Classic #{gutenberg_id}", gutenberg_id: gutenberg_id)
      book.cover.attach(io: StringIO.new(Vips::Image.black(4, 6).pngsave_buffer), filename: "cover.png", content_type: "image/png")
    end
  end

  it "loads every classic's cover without extra queries per book" do
    get "/auth/google_oauth2/callback"
    uploader = GrownUp.find_by!(email: "alex@example.com")

    add_classics(Book::CLASSIC_GUTENBERG_IDS.first(1), uploader)

    expect_no_extra_queries("/books/new") { add_classics(Book::CLASSIC_GUTENBERG_IDS.drop(1), uploader) }
    expect(response.body.scan("Cover of Classic").size).to eq(Book::CLASSIC_GUTENBERG_IDS.size)
  end
end
