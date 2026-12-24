require "rails_helper"

RSpec.describe Packs::Status do
  let(:book) { create_peter_pan }
  let(:group) { book.uploader.shelve!(book).reading_groups.create!(name: "Bedtime with Mia", age_range: "4_5", sections: %w[ before_reading ]) }
  let(:chapters) { book.chapters.order(:position).to_a }
  let(:chapter) { chapters.second }

  def refuse_analysis_of(position)
    book.chapters.find_by!(position: position).update!(analysis_refused_at: Time.current)
  end

  def finished_pack_for(chapter)
    pack = ChapterPack.for(chapter, "4_5")
    pack.update!(scene_plan: { "scenes" => [ { "position" => 1, "moment" => "Peter flies in", "subject_keys" => [], "opening" => true } ] })
    pack.pictures.create!(position: 1, kind: "scene", plan: {}, status: "drawn")
    pack.pack_sections.create!(key: "before_reading", activities: [], status: "written")
    pack
  end

  def pack_being_made_for(chapter, sections)
    pack = ChapterPack.for(chapter, "4_5")
    pack.request_sections!(sections)
    pack.keep_working!
  end

  def statuses_of_every_chapter
    chapters.to_h { |each| [ each.id, described_class.of(group, each) ] }
  end

  it "calls a chapter with no pack missing" do
    expect(described_class.of(group, chapter)).to eq(:missing)
  end

  it "calls a chapter unavailable when an earlier chapter's analysis was refused" do
    refuse_analysis_of(1)

    expect(described_class.of(group, chapter)).to eq(:unavailable)
  end

  it "calls a chapter unavailable when its own analysis was refused" do
    refuse_analysis_of(2)

    expect(described_class.of(group, chapter)).to eq(:unavailable)
  end

  it "ignores a refused analysis in a later chapter" do
    refuse_analysis_of(3)

    expect(described_class.of(group, chapter)).to eq(:missing)
  end

  it "calls a chapter making while its pack is being made with the group's sections" do
    pack_being_made_for(chapter, %w[ before_reading play ])

    expect(described_class.of(group, chapter)).to eq(:making)
  end

  it "calls a chapter missing while its pack is being made without the group's sections, so the group can ask for them" do
    pack_being_made_for(chapter, %w[ play ])

    expect(described_class.of(group, chapter)).to eq(:missing)
  end

  it "calls a chapter ready when its pack has every picture and the group's sections" do
    finished_pack_for(chapter)

    expect(described_class.of(group, chapter)).to eq(:ready)
  end

  it "gives each chapter the same status as the whole-book list does" do
    finished_pack_for(chapters.first)
    pack_being_made_for(chapter, group.sections)
    refuse_analysis_of(3)

    expect(statuses_of_every_chapter).to eq(described_class.for(group))
    expect(statuses_of_every_chapter.values).to eq(%i[ ready making unavailable ])
  end
end
