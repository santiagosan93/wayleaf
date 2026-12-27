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

  def make_jobs
    enqueued_jobs.select { |job| job["job_class"] == "MakePackJob" }
  end

  def drain_jobs
    perform_enqueued_jobs(only: PACK_JOBS) { block_given? ? yield : perform_enqueued_jobs(only: PACK_JOBS) }
  end

  def pack_for(chapter, age_range = "4_5")
    ChapterPack.find_by!(chapter: chapter, age_range: age_range)
  end

  def mark_made(chapter, age_range: "4_5")
    ChapterPack.for(chapter, age_range).update_columns(made_at: Time.current)
  end

  def making_pack(chapter, age_range: "4_5")
    pack = ChapterPack.for(chapter, age_range)
    pack.request_sections!(ActivitySection.keys)
    pack.keep_working!
    pack
  end

  def read_chapter(chapter, *subject_keys)
    first = chapter.book.chapters.first

    subject_keys.each do |key|
      subject = chapter.book.subjects.find_or_create_by!(key: key) do |created|
        created.assign_attributes(kind: "character", name: key.humanize, first_chapter: first)
      end

      subject.looks.find_or_create_by!(from_chapter: first) { |look| look.design_card = {} }
    end

    chapter.update!(analysis: { "subjects_present" => subject_keys }, analyzed_at: Time.current)
  end

  def draw_sheets(chapter, age_range: "4_5", status: "drawn")
    Sheets::ForChapter.looks(chapter).each { |look| look.sheet_for(age_range).update!(status: status) }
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
