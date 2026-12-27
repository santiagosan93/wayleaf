module Packs
  class ChapterLocks
    OPEN_AT_ONCE = 2
    FIRST_IN_LINE = %i[ making making_for_others waiting ].freeze

    def self.record_made(pack)
      return if pack.made? || !pack.finished?

      before = Status.around(pack)
      Broadcast.opened_by(pack, before) if pack.record_made!
    end

    def initialize(places)
      @places = places
    end

    def locked?(chapter_id)
      @places.key?(chapter_id) && open.exclude?(chapter_id)
    end

    def open
      @open ||= in_line.first(OPEN_AT_ONCE)
    end

    def moved_by(chapter_id)
      first = @places.keys.first(OPEN_AT_ONCE)

      first.include?(chapter_id) ? [] : first | open
    end

    private

      def in_line
        @places.keys.sort_by.with_index { |chapter_id, index| [ FIRST_IN_LINE.index(@places[chapter_id]), index ] }
      end
  end
end
