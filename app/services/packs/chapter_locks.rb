module Packs
  class ChapterLocks
    UNMADE_OPEN_AT_ONCE = 2

    def self.among(chapter_ids, made_ids)
      (chapter_ids - made_ids).drop(UNMADE_OPEN_AT_ONCE).to_set
    end

    def self.of(book_id, age_range)
      chapter_ids = Chapter.where(book_id: book_id).order(:position).ids
      among(chapter_ids, ChapterPack.made.where(chapter_id: chapter_ids, age_range: age_range).pluck(:chapter_id))
    end

    def self.record_made(pack)
      return if pack.made? || !pack.finished?

      book_id = pack.chapter.book_id
      locked = of(book_id, pack.age_range)
      return unless pack.record_made!

      opened = locked - of(book_id, pack.age_range)
      Chapter.where(id: opened).order(:position).each { |chapter| Broadcast.row(chapter, pack.age_range) }
    end
  end
end
