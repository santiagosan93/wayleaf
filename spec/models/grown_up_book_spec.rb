require "rails_helper"

RSpec.describe GrownUpBook do
  it "lets a grown-up hold a book only once" do
    grown_up = create_grown_up
    book = create_book(uploader: grown_up)
    grown_up.grown_up_books.create!(book: book)

    duplicate = grown_up.grown_up_books.build(book: book)

    expect(duplicate).not_to be_valid
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
