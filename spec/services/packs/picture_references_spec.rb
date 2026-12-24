require "rails_helper"

RSpec.describe Packs::PictureReferences do
  subject(:references) { described_class.new(scene_numbers: [ 1, 2, 3, 4, 5 ], coloring_number: 6) }

  def activity(text, positions = [])
    { "picture_positions" => positions, "parts" => [ { "audience" => "grown_up", "text" => text } ] }
  end

  {
    "Show picture 2." => [ 2 ],
    "Lay scene cards 2, 3, 4 and 5 in front of the kids." => [ 2, 3, 4, 5 ],
    "Show pictures 2 to 4." => [ 2, 3, 4 ],
    "Card 2 when the dwarf bows. Card 3 when they fall." => [ 2, 3 ],
    "Point at picture one." => [ 1 ],
    "Show the last picture again." => [ 5 ],
    "Hand out the coloring page." => [ 6 ],
    "Give each kid a 3-by-3 card with little drawings." => [],
    "Point to things in the pictures one at a time." => []
  }.each do |text, numbers|
    it "reads #{numbers.inspect} in #{text.inspect}" do
      expect(references.numbers(activity(text))).to match_array(numbers)
    end
  end

  it "misses an activity when a picture it names or points at is not there" do
    expect(references.missing?(activity("Show picture 3."), [ 1, 2 ])).to be(true)
    expect(references.missing?(activity("Guess.", [ 1 ]), [ 2 ])).to be(true)
    expect(references.missing?(activity("Show picture 2."), [ 1, 2 ])).to be(false)
  end

  it "misses talk about unnumbered pictures only when no scene picture is left" do
    text = "Point to things in the pictures one at a time."

    expect(references.missing?(activity(text), [ 2, 6 ])).to be(false)
    expect(references.missing?(activity(text), [ 6 ])).to be(true)
    expect(references.missing?(activity("Lay the four scene cards on the floor."), [])).to be(true)
  end

  it "leaves alone a child's own drawing" do
    expect(references.missing?(activity("Tell me about your picture."), [])).to be(false)
  end
end
