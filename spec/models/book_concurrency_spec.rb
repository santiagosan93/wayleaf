require "rails_helper"

RSpec.describe Book, "approving chapters from two connections at once" do
  self.use_transactional_tests = false

  let!(:uploader) { create_grown_up(email: "concurrent@example.com") }
  let!(:book) { create_book(uploader: uploader, approved: false, chapter_titles: %w[A B C D E F]) }

  after do
    book.destroy
    uploader.destroy
  end

  def approve_together(*removals)
    ready = Queue.new
    start = Queue.new

    threads = removals.map do |ids|
      Thread.new do
        Rails.application.executor.wrap do
          copy = Book.find(book.id)
          ready << true
          start.pop
          copy.approve_chapters!(removing: ids)
        end
      end
    end

    removals.size.times { ready.pop }
    removals.size.times { start << true }
    threads.each(&:join)
  end

  it "applies one removal set only and leaves positions contiguous" do
    approve_together(book.chapters.where(title: %w[A B]).pluck(:id), book.chapters.where(title: %w[C D]).pluck(:id))

    positions = book.chapters.reload.map(&:position)
    expect(positions).to eq((1..positions.size).to_a)
    expect(positions.size).to eq(4)
    expect(book.reload).to be_chapters_approved
  end
end
