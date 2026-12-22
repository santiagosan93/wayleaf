require "rails_helper"

RSpec.describe Books::Add, "adding the same Gutenberg book at once" do
  self.use_transactional_tests = false

  let!(:first_grown_up) { create_grown_up(email: "first-concurrent@example.com") }
  let!(:second_grown_up) { create_grown_up(email: "second-concurrent@example.com") }

  after do
    GrownUpBook.where(grown_up_id: [ first_grown_up.id, second_grown_up.id ]).delete_all
    Book.where(gutenberg_id: 16).destroy_all
    first_grown_up.destroy
    second_grown_up.destroy
  end

  def add_together(*grown_ups)
    ready = Queue.new
    start = Queue.new

    threads = grown_ups.map do |grown_up|
      Thread.new do
        Rails.application.executor.wrap do
          file = uploaded_epub(peter_pan_fixture)
          ready << true
          start.pop
          described_class.call(grown_up: grown_up, file: file)
        end
      end
    end

    grown_ups.size.times { ready.pop }
    grown_ups.size.times { start << true }
    threads.each(&:join)
  end

  it "keeps one book and shelves it for both grown-ups" do
    expect { add_together(first_grown_up, second_grown_up) }.not_to raise_error

    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(GrownUpBook.where(grown_up_id: [ first_grown_up.id, second_grown_up.id ]).count).to eq(2)
  end

  it "keeps one book and one shelf entry when one grown-up adds it twice" do
    expect { add_together(first_grown_up, first_grown_up) }.not_to raise_error

    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(first_grown_up.grown_up_books.count).to eq(1)
  end
end
