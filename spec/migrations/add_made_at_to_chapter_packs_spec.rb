require "rails_helper"
require Rails.root.join("db/migrate/20261226200000_add_made_at_to_chapter_packs.rb").to_s

RSpec.describe AddMadeAtToChapterPacks do
  let(:book) { create_book(uploader: create_grown_up, chapter_titles: %w[ One Two Three Four Five Six Seven Eight ]) }

  def pack(number, sections: [ "play", "making" ])
    stored_pack(book.chapters.find_by!(position: number), sections: sections)
  end

  def run(direction)
    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(direction) }
    ActiveRecord::Base.connection.clear_cache!
    ChapterPack.reset_column_information
  end

  def migrate_again
    run(:down)
    run(:up)
  end

  after { ChapterPack.reset_column_information }

  it "marks the packs whose planned pictures and asked-for sections are all finished, and no others" do
    finished = pack(1)

    refused = pack(2)
    refused.pictures.first.update!(status: :refused)
    refused.pack_sections.first.update!(status: :refused)

    nothing_chosen = pack(3, sections: [])

    half_made = pack(4)
    half_made.pictures.last.update!(status: :pending)

    missing_a_section = pack(5)
    missing_a_section.pack_sections.find_by!(key: "making").destroy!

    stopped = pack(6)
    stopped.pictures.last.destroy!
    stopped.update!(out_of_service_at: Time.current)

    unplanned = ChapterPack.for(book.chapters.find_by!(position: 7), "4_5")

    missing_the_coloring_page = pack(8)
    missing_the_coloring_page.pictures.find_by!(kind: "coloring").destroy!

    expected = [ finished, refused, nothing_chosen ].map(&:id)
    left = [ half_made, missing_a_section, stopped, unplanned, missing_the_coloring_page ].map(&:id)
    expect(ChapterPack.order(:id).select(&:finished?).map(&:id)).to eq(expected)

    migrate_again

    expect(ChapterPack.made.order(:id).ids).to eq(expected)
    expect(ChapterPack.where(made_at: nil).order(:id).ids).to eq(left)
  end

  it "marks a pack with no coloring page" do
    drawn = pack(1)
    drawn.update!(scene_plan: drawn.scene_plan.merge("coloring" => nil))

    migrate_again

    expect(ChapterPack.made.ids).to eq([ drawn.id ])
  end
end
