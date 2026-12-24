module Packs
  class Make
    def self.call(pack)
      new(pack).call
    end

    def initialize(pack)
      @pack = pack
      @chapter = pack.chapter
    end

    def call
      return :done if finished?

      @pack.keep_working!
      return refuse if Analysis::AnalyseThrough.call(@chapter) { @pack.keep_working! } == :refused

      ensure_sheets
      PlanScenes.call(@pack) if sheets_finished? && !@pack.reload.planned?

      if @pack.planned?
        ensure_pictures
        ensure_sections
      end

      finished? ? :done : :waiting
    end

    private

      def finished?
        ChapterPack.includes(:pictures, :pack_sections).find(@pack.id).finished?
      end

      def refuse
        @pack.destroy!
        :refused
      end

      def looks
        @looks ||= Sheets::ForChapter.looks(@chapter.reload)
      end

      def due?(record)
        return true if record.previously_new_record?

        record.stale? && record.touch
      end

      def ensure_sheets
        looks.each do |look|
          EnsureSheetJob.perform_later(look.id, @pack.age_range) if due?(look.sheet_for(@pack.age_range))
        end
      end

      def sheets_finished?
        looks.all? { |look| look.sheets.finished.exists?(age_range: @pack.age_range) }
      end

      def ensure_pictures
        @pack.planned_pictures.each do |planned|
          EnsurePictureJob.perform_later(@pack.id, planned["position"]) if due?(@pack.picture_for(planned))
        end
      end

      def ensure_sections
        @pack.requested_sections.each do |key|
          EnsureSectionJob.perform_later(@pack.id, key) if due?(@pack.section_for(key))
        end
      end
  end
end
