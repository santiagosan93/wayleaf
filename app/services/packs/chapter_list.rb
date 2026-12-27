module Packs
  class ChapterList
    attr_reader :reading_group, :chapters, :states, :steps, :outage_reasons

    def initialize(reading_group)
      @reading_group = reading_group
      @chapters = reading_group.book.chapters.to_a
      @states = Status.for(reading_group, @chapters)
      @steps = Steps.current(in_state(:making), reading_group.age_range)
      @outage_reasons = Status.outage_reasons(in_state(:out_of_service), reading_group.age_range)
    end

    private

      def in_state(state) = chapters.select { |chapter| states[chapter.id] == state }
  end
end
