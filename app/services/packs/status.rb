module Packs
  class Status
    def self.for(reading_group, chapters = reading_group.book.chapters.to_a)
      packs = ChapterPack.where(chapter_id: chapters.map(&:id), age_range: reading_group.age_range).includes(:pictures, :pack_sections).index_by(&:chapter_id)
      refused = false

      chapters.to_h do |chapter|
        refused ||= chapter.analysis_refused?
        [ chapter.id, refused ? :unavailable : (packs[chapter.id]&.state_for(reading_group.sections) || :missing) ]
      end
    end

    def self.of(reading_group, chapter)
      return :unavailable if chapter.up_to_here.where.not(analysis_refused_at: nil).exists?

      pack = ChapterPack.includes(:pictures, :pack_sections).find_by(chapter: chapter, age_range: reading_group.age_range)
      pack&.state_for(reading_group.sections) || :missing
    end
  end
end
