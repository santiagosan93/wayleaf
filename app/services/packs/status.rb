module Packs
  class Status
    STARTABLE = %i[ missing out_of_service ].freeze

    def self.for(reading_group, chapters = reading_group.book.chapters.to_a)
      new(chapters, reading_group.age_range).states_for(reading_group.sections)
    end

    def self.of(reading_group, chapter)
      of_book(chapter.book_id, reading_group.age_range).states_for(reading_group.sections).fetch(chapter.id, :missing)
    end

    def self.around(pack)
      of_book(pack.chapter.book_id, pack.age_range)
    end

    def self.of_book(book_id, age_range)
      new(Chapter.where(book_id: book_id).order(:position).select(:id, :analysis_refused_at).to_a, age_range)
    end

    def self.outage_reasons(chapters, age_range)
      ChapterPack.where(chapter: chapters, age_range: age_range).pluck(:chapter_id, :out_of_service_reason).to_h
    end

    def initialize(chapters, age_range)
      @chapter_ids = chapters.map(&:id)
      @readable_ids = chapters.take_while { |chapter| !chapter.analysis_refused? }.map(&:id).to_set
      @packs = ChapterPack.where(chapter_id: @chapter_ids, age_range: age_range).includes(:pictures, :pack_sections).index_by(&:chapter_id)
      @unlimited_states = {}
    end

    def outage_reason(chapter_id)
      @packs[chapter_id]&.out_of_service_reason
    end

    def states_for(sections)
      locks = locks_for(sections)

      unlimited_states(sections).to_h { |chapter_id, state| [ chapter_id, STARTABLE.include?(state) && locks.locked?(chapter_id) ? :locked : state ] }
    end

    def locks_for(sections, until_marked: false)
      places = unlimited_states(sections).to_h { |chapter_id, state| [ chapter_id, place_of(@packs[chapter_id], state, until_marked) ] }
      ChapterLocks.new(places.compact)
    end

    private

      def unlimited_states(sections)
        @unlimited_states[sections] ||= @chapter_ids.to_h do |chapter_id|
          state = @packs[chapter_id]&.state_for(sections) || :missing
          [ chapter_id, @readable_ids.include?(chapter_id) ? state : :unavailable ]
        end
      end

      def place_of(pack, state, until_marked)
        finished = state == :ready || pack&.finished?
        return if state == :unavailable || pack&.made? || (finished && !until_marked)
        return :making if state == :making

        finished || pack&.being_made? ? :making_for_others : :waiting
      end
  end
end
