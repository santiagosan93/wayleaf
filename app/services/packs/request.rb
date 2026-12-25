module Packs
  class Request
    STARTABLE = %i[ missing out_of_service ].freeze

    def self.call(reading_group, chapter)
      new(reading_group, chapter).call
    end

    def initialize(reading_group, chapter)
      @reading_group = reading_group
      @chapter = chapter
    end

    def call
      return :unavailable if Status.of(@reading_group, @chapter) == :unavailable

      pack = pack_of_a_book_that_stays
      return :removed unless pack

      sections = @reading_group.sections

      outcome = pack.with_lock do
        pack.request_sections!(sections)
        state = pack.state_for(sections)
        next state unless STARTABLE.include?(state)

        pack.start_working!
        :started
      end

      queue(pack) if outcome == :started
      outcome
    rescue ActiveRecord::RecordNotFound, ActiveRecord::InvalidForeignKey
      :removed
    end

    private

      def queue(pack)
        MakePackJob.perform_later(pack.id)
      rescue StandardError
        pack.stop_working!
        raise
      end

      def pack_of_a_book_that_stays
        Book.transaction do
          next unless Book.lock("FOR SHARE").exists?(id: @chapter.book_id)

          ChapterPack.for(@chapter, @reading_group.age_range)
        end
      end
  end
end
