require "rails_helper"

RSpec.describe Books::Add, "adding the same Gutenberg book at once", :concurrent do
  let!(:first_grown_up) { create_grown_up(email: "first-concurrent@example.com") }
  let!(:second_grown_up) { create_grown_up(email: "second-concurrent@example.com") }

  def add(grown_up)
    file = uploaded_epub(peter_pan_fixture)
    -> { described_class.call(grown_up: grown_up, file: file) }
  end

  it "keeps one book and shelves it for both grown-ups" do
    expect { concurrently(add(first_grown_up), add(second_grown_up)) }.not_to raise_error

    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(GrownUpBook.where(grown_up_id: [ first_grown_up.id, second_grown_up.id ]).count).to eq(2)
  end

  it "keeps one book and one shelf entry when one grown-up adds it twice" do
    expect { concurrently(add(first_grown_up), add(first_grown_up)) }.not_to raise_error

    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(first_grown_up.grown_up_books.count).to eq(1)
  end
end
