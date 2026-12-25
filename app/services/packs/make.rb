module Packs
  class Make
    def self.call(pack, progress = Progress.new(pack))
      new(pack, progress).call
    end

    def initialize(pack, progress)
      @pack = pack
      @progress = progress
      @chapter = pack.chapter
    end

    def call
      return :done if finished?
      return :out_of_service if @pack.out_of_service?

      @pack.keep_working!
      return refuse if Analysis::AnalyseThrough.call(@chapter) { @pack.keep_working! } == :refused

      @progress.announce
      ensure_sheets
      plan_scenes if sheets_finished? && !@pack.reload.planned?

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

      def plan_scenes
        @progress.announce
        PlanScenes.call(@pack)
        @progress.announce
      end

      def looks
        @looks ||= Sheets::ForChapter.looks(@chapter.reload)
      end

      def due?(record)
        return true if record.previously_new_record?

        record.stale? && record.touch
      end

      def ensure_sheets
        stored = sheets.index_by(&:look_id)

        looks.each do |look|
          EnsureSheetJob.perform_later(look.id, @pack.age_range) if due?(stored[look.id] || look.sheet_for(@pack.age_range))
        end
      end

      def sheets_finished?
        Sheet.unfinished_look_ids(looks, @pack.age_range).empty?
      end

      def sheets
        Sheet.where(look: looks, age_range: @pack.age_range)
      end

      def ensure_pictures
        stored = @pack.pictures.reload.index_by(&:position)

        @pack.planned_pictures.each do |planned|
          position = planned["position"]
          EnsurePictureJob.perform_later(@pack.id, position) if due?(stored[position] || @pack.picture_for(planned))
        end
      end

      def ensure_sections
        stored = @pack.pack_sections.reload.index_by(&:key)

        @pack.requested_sections.each do |key|
          EnsureSectionJob.perform_later(@pack.id, key) if due?(stored[key] || @pack.section_for(key))
        end
      end
  end
end
