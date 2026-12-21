require "rails_helper"

RSpec.describe Chapter do
  describe "#first_line" do
    it "skips the heading and returns the opening of the body" do
      chapter = described_class.new(title: "Chapter I. PETER BREAKS THROUGH", text: "Chapter I.\nPETER BREAKS THROUGH\n\nAll children, except one, grow up.\n\nThey soon know.")

      expect(chapter.first_line).to eq("All children, except one, grow up.")
    end

    it "falls back to the heading when there is nothing else" do
      expect(described_class.new(title: "Contents", text: "Contents").first_line).to eq("Contents")
    end

    it "shortens long lines" do
      chapter = described_class.new(title: "A", text: "A\n\n#{'word ' * 100}")

      expect(chapter.first_line.length).to be <= 120
    end
  end
end
