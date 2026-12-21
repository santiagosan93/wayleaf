require "rails_helper"

RSpec.describe "The classics shortlist" do
  def add_classics(gutenberg_ids, uploader)
    gutenberg_ids.each do |gutenberg_id|
      book = create_book(uploader: uploader, title: "Classic #{gutenberg_id}", gutenberg_id: gutenberg_id)
      book.cover.attach(io: StringIO.new(Vips::Image.black(4, 6).pngsave_buffer), filename: "cover.png", content_type: "image/png")
    end
  end

  def shortlist_query_count
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get new_book_path }
    expect(response).to have_http_status(:ok)
    count
  end

  it "loads every classic's cover without extra queries per book" do
    get "/auth/google_oauth2/callback"
    uploader = GrownUp.find_by!(email: "alex@example.com")

    add_classics(Book::CLASSIC_GUTENBERG_IDS.first(1), uploader)
    with_one = shortlist_query_count

    add_classics(Book::CLASSIC_GUTENBERG_IDS.drop(1), uploader)
    with_all = shortlist_query_count

    expect(response.body.scan("Cover of Classic").size).to eq(Book::CLASSIC_GUTENBERG_IDS.size)
    expect(with_all).to eq(with_one)
  end
end
