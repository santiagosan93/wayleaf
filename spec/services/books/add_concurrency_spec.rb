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

  it "keeps one book of the grown-up's own when the same upload is sent twice at once" do
    path = build_epub
    send_form = -> { described_class.call(grown_up: first_grown_up, file: uploaded_epub(path), token: "from-one-form") }

    books = concurrently(send_form, send_form).map(&:book)

    expect(books.uniq.size).to eq(1)
    expect(Book.count).to eq(1)
  end

  describe "the same upload sent twice, ticked public only once" do
    let(:path) { build_epub }

    def send_form(public:)
      -> { described_class.call(grown_up: first_grown_up, file: uploaded_epub(path), token: "from-one-form", public: public) }
    end

    it "leaves one public book when both arrive at once" do
      concurrently(send_form(public: true), send_form(public: false))

      expect(Book.sole).to be_public
    end

    it "leaves one public book when the ticked one loses the race to create it" do
      pausing_after_read("books", 1, request: send_form(public: true), meanwhile: send_form(public: false))

      expect(Book.sole).to be_public
    end

    it "leaves one public book when the unticked one loses the race to create it" do
      pausing_after_read("books", 1, request: send_form(public: false), meanwhile: send_form(public: true))

      expect(Book.sole).to be_public
    end
  end

  it "keeps one book and one shelf entry when one grown-up adds it twice" do
    expect { concurrently(add(first_grown_up), add(first_grown_up)) }.not_to raise_error

    expect(Book.where(gutenberg_id: 16).count).to eq(1)
    expect(first_grown_up.grown_up_books.count).to eq(1)
  end
end
