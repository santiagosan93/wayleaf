module Packs
  class Progress
    attr_reader :shown

    def initialize(pack, shown = nil)
      @pack = pack
      @shown = shown
    end

    def announce
      return if @shown == Steps::ALL.size - 1

      step = Steps.of(@pack.chapter.reload, @pack.age_range)
      return if step == @shown

      @shown = step if deliver { Broadcast.call(@pack, only: :making, step: step) }
      @pack.reload
      deliver { Broadcast.call(@pack) } if @pack.out_of_service? || !@pack.being_worked_on?
    end

    private

      def deliver
        yield
        true
      rescue StandardError => error
        Rails.logger.error("[Packs::Progress] Couldn't show how far pack #{@pack.id} has got: #{error.message}")
        false
      end
  end
end
