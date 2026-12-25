module Packs
  class Steps
    Step = Data.define(:label, :reached)
    Saved = Data.define(:analysed, :sheets_finished, :planned)

    ALL = [
      Step.new(label: "Reading the chapter", reached: ->(_saved) { true }),
      Step.new(label: "Drawing the characters", reached: ->(saved) { saved.analysed }),
      Step.new(label: "Planning the scenes", reached: ->(saved) { saved.analysed && saved.sheets_finished }),
      Step.new(label: "Drawing pictures and writing activities", reached: ->(saved) { saved.planned })
    ].freeze

    def self.current(chapters, age_range)
      new(chapters, age_range).current
    end

    def self.of(chapter, age_range)
      current([ chapter ], age_range).fetch(chapter.id)
    end

    def initialize(chapters, age_range)
      @chapters = chapters
      @age_range = age_range
    end

    def current
      @chapters.to_h { |chapter| [ chapter.id, number_of(saved(chapter)) ] }
    end

    private

      def number_of(saved)
        ALL.rindex { |step| step.reached.call(saved) }
      end

      def saved(chapter)
        Saved.new(analysed: chapter.analysed?, sheets_finished: !waiting_for_sheets.include?(chapter.id), planned: planned.include?(chapter.id))
      end

      def planned
        @planned ||= ChapterPack.planned.where(chapter: @chapters, age_range: @age_range).pluck(:chapter_id).to_set
      end

      def waiting_for_sheets
        @waiting_for_sheets ||= begin
          looks = Sheets::ForChapter.looks_by_chapter(read_and_unplanned)
          unfinished = Sheet.unfinished_look_ids(looks.values.flatten, @age_range)

          looks.filter_map { |chapter_id, needed| chapter_id if needed.map(&:id).intersect?(unfinished) }.to_set
        end
      end

      def read_and_unplanned
        @chapters.select { |chapter| chapter.analysed? && !planned.include?(chapter.id) }
      end
  end
end
