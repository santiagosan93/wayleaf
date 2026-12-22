require "rails_helper"

RSpec.describe Book, "approving chapters from two connections at once", :concurrent do
  let!(:uploader) { create_grown_up(email: "concurrent@example.com") }
  let!(:book) { create_book(uploader: uploader, approved: false, chapter_titles: %w[A B C D E F]) }

  def approve(ids)
    copy = Book.find(book.id)
    -> { copy.approve_chapters!(removing: ids) }
  end

  it "applies one removal set only and leaves positions contiguous" do
    concurrently(approve(book.chapters.where(title: %w[A B]).pluck(:id)), approve(book.chapters.where(title: %w[C D]).pluck(:id)))

    positions = book.chapters.reload.map(&:position)
    expect(positions).to eq((1..positions.size).to_a)
    expect(positions.size).to eq(4)
    expect(book.reload).to be_chapters_approved
  end
end
