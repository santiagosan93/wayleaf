module Packs
  class Status
    STARTABLE = %i[ missing out_of_service ].freeze

    def self.for(reading_group, chapters = reading_group.book.chapters.to_a)
      packs = ChapterPack.where(chapter_id: chapters.map(&:id), age_range: reading_group.age_range).includes(:pictures, :pack_sections).index_by(&:chapter_id)
      locked = ChapterLocks.among(chapters.map(&:id), packs.values.select(&:made?).map(&:chapter_id))
      refused = false

      chapters.to_h do |chapter|
        refused ||= chapter.analysis_refused?
        [ chapter.id, refused ? :unavailable : state_of(packs[chapter.id], reading_group.sections, locked: locked.include?(chapter.id)) ]
      end
    end

    def self.state_of(pack, sections, locked:)
      state = pack&.state_for(sections) || :missing
      locked && STARTABLE.include?(state) ? :locked : state
    end

    def self.outage_reasons(chapters, age_range)
      ChapterPack.where(chapter: chapters, age_range: age_range).pluck(:chapter_id, :out_of_service_reason).to_h
    end

    def self.of(reading_group, chapter)
      new(chapter, reading_group.age_range).state_for(reading_group.sections)
    end

    def initialize(chapter, age_range)
      @unavailable = chapter.up_to_here.where.not(analysis_refused_at: nil).exists?
      @pack = ChapterPack.includes(:pictures, :pack_sections).find_by(chapter: chapter, age_range: age_range)
      @locked = ChapterLocks.of(chapter.book_id, age_range).include?(chapter.id)
    end

    def outage_reason
      @pack&.out_of_service_reason
    end

    def state_for(sections)
      return :unavailable if @unavailable

      self.class.state_of(@pack, sections, locked: @locked)
    end
  end
end
