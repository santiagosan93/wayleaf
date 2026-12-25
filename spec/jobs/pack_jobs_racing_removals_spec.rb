require "rails_helper"

RSpec.describe "A pack job whose book is removed while it runs", :concurrent do
  include ActiveJob::TestHelper

  let(:alex) { create_grown_up }

  def planned_pack
    book = create_peter_pan(uploader: alex)
    pack = making_pack(book.chapters.find_by!(position: 2))
    read_chapter(pack.chapter, "wendy", "peter")
    draw_sheets(pack.chapter)
    pack.update!(scene_plan: stored_scene_plan)
    pack
  end

  def removals_after_reads_of(table, job, arguments)
    (1..RemovalRaces::MOST_READS + 1).take_while do |read|
      pack = planned_pack
      performed = arguments.call(pack)
      book = pack.chapter.book

      pausing_after_read(table, read, request: -> { job.perform_now(*performed) }, meanwhile: -> { book.destroy! }).last
    end
  end

  {
    EnsurePictureJob => [ %w[ chapter_packs pictures ], ->(pack) { [ pack.id, 1 ] } ],
    EnsureSectionJob => [ %w[ chapter_packs pack_sections ], ->(pack) { [ pack.id, "play" ] } ],
    MakePackJob => [ %w[ chapter_packs pictures pack_sections ], ->(pack) { [ pack.id ] } ],
    EnsureSheetJob => [ %w[ looks sheets ], ->(pack) { [ Sheets::ForChapter.looks(pack.chapter).first.id, "8_10" ] } ]
  }.each do |job, (tables, arguments)|
    tables.each do |table|
      it "doesn't fail #{job.name} when the removal lands just after any read of #{table}" do
        expect(removals_after_reads_of(table, job, arguments).size).to be_between(1, RemovalRaces::MOST_READS)
      end
    end
  end
end
