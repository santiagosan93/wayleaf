require "rails_helper"

RSpec.describe ReadingGroup do
  let(:grown_up_book) { create_grown_up.grown_up_books.create!(book: create_book(uploader: create_grown_up(email: "up@example.com"))) }

  def build_group(**attributes)
    grown_up_book.reading_groups.build({ name: "Bedtime with Mia", age_range: "4_5" }.merge(attributes))
  end

  it "is valid with a name and an age range, and starts with every section and everyone-for-themselves scoring" do
    group = build_group

    expect(group).to be_valid
    expect(group.sections).to eq(ActivitySection.keys)
    expect(group).to be_everyone
  end

  it "needs a name" do
    expect(build_group(name: " ")).not_to be_valid
  end

  it "accepts only the four age ranges" do
    expect(AgeRange.keys).to eq(%w[ 4_5 6_7 8_10 11_13 ])
    AgeRange.keys.each { |key| expect(build_group(age_range: key)).to be_valid }

    expect(build_group(age_range: "2_3")).not_to be_valid
    expect(build_group(age_range: nil)).not_to be_valid
  end

  it "accepts only everyone and team as score modes" do
    expect(build_group(score_mode: "team")).to be_valid
    expect(build_group(score_mode: "boss_fight")).not_to be_valid
  end

  it "accepts any subset of the six sections, including none" do
    expect(ActivitySection.keys.size).to eq(6)
    expect(build_group(sections: %w[ making play ])).to be_valid
    expect(build_group(sections: [])).to be_valid
    expect(build_group(sections: [ "", "making", "making" ]).sections).to eq([ "making" ])
  end

  it "refuses a section that is not in the list" do
    expect(build_group(sections: %w[ making homework ])).not_to be_valid
  end

  it "stores sections in the fixed order whatever order they were given" do
    expect(build_group(sections: %w[ play before_reading making ]).sections).to eq(%w[ before_reading making play ])
  end

  it "tells a grown-up in plain words what to fix" do
    group = build_group(age_range: nil, score_mode: "boss_fight", sections: %w[ homework ])
    group.valid?

    expect(group.errors.full_messages).to eq([ "Score mode isn't one of the two choices", "Choose an age range.", "Sections can only be ones Wayleaf offers" ])
  end

  it "keeps the sections it was saved with" do
    group = build_group(sections: %w[ play ])
    group.save!

    expect(described_class.find(group.id).sections).to eq([ "play" ])
  end
end
