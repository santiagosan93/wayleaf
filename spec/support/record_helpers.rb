module RecordHelpers
  def create_grown_up(name: "Alex Rivera", email: "alex@example.com", google_uid: nil)
    GrownUp.create!(name: name, email: email, google_uid: google_uid || "uid-#{email}")
  end

  def create_book(uploader:, title: "Peter Pan", author: "J. M. Barrie", gutenberg_id: nil, approved: true, public: false, chapter_titles: [ "Chapter I", "Chapter II" ])
    book = Book.create!(title: title, author: author, gutenberg_id: gutenberg_id, uploader: uploader, public: public, chapters_approved_at: (Time.current if approved))

    chapter_titles.each.with_index(1) do |chapter_title, position|
      book.chapters.create!(position: position, title: chapter_title, text: "#{chapter_title}\n\nOnce upon a time.")
    end

    book
  end
end

RSpec.configure do |config|
  config.include RecordHelpers
end
