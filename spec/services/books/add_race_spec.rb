require "rails_helper"

RSpec.describe Books::Add, "when the shelf entry appears after the lookup" do
  let(:grown_up) { create_grown_up }

  def stub_first_lookup_missing
    shelf = grown_up.grown_up_books
    calls = 0

    allow(shelf).to receive(:find_by).and_wrap_original do |original, *args, **kwargs|
      calls += 1
      calls == 1 ? nil : original.call(*args, **kwargs)
    end
  end

  def add
    described_class.call(grown_up: grown_up, file: uploaded_epub(peter_pan_fixture))
  end

  it "returns the existing entry when validation catches the duplicate" do
    existing = add
    stub_first_lookup_missing

    expect(add).to eq(existing)
    expect(grown_up.grown_up_books.count).to eq(1)
  end

  it "returns the existing entry when the unique index catches the duplicate" do
    existing = add
    allow(grown_up.grown_up_books).to receive(:find_or_create_by!).and_raise(ActiveRecord::RecordNotUnique)

    expect(add).to eq(existing)
    expect(grown_up.grown_up_books.count).to eq(1)
  end
end
