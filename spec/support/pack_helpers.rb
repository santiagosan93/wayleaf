module PackHelpers
  CHAPTER_TWO_TEXT = <<~TEXT.freeze
    Chapter II

    Peter came in through the window. He wanted his shadow, and he looked under the beds for it.
    The children saw him fly, fly, fly around the nursery.
  TEXT

  def create_peter_pan(uploader: create_grown_up, gutenberg_id: 16)
    book = create_book(uploader: uploader, title: "Peter Pan", gutenberg_id: gutenberg_id, chapter_titles: [ "Chapter I", "Chapter II", "Chapter III" ])
    book.chapters.find_by!(position: 2).update!(text: CHAPTER_TWO_TEXT)
    book
  end

  PACK_JOBS = [ MakePackJob, EnsureSheetJob, EnsurePictureJob, EnsureSectionJob ].freeze

  def drain_jobs
    perform_enqueued_jobs(only: PACK_JOBS) { block_given? ? yield : perform_enqueued_jobs(only: PACK_JOBS) }
  end

  def pack_for(chapter, age_range = "4_5")
    ChapterPack.find_by!(chapter: chapter, age_range: age_range)
  end

  def make_pack(group, chapter)
    pack = ChapterPack.for(chapter, group.age_range)
    pack.request_sections!(group.sections)
    drain_jobs { MakePackJob.perform_later(pack.id) }
    pack.reload
  end
end

RSpec.configure do |config|
  config.include PackHelpers
end
