module Packs
  class RetryPicture
    def self.call(picture, token)
      new(picture, token).call
    end

    def initialize(picture, token)
      @picture = picture
      @token = token
    end

    def call
      return unless @picture.retry_held?(@token)

      drawing = DrawPicture.new(@picture.chapter_pack, @picture.position)
      store(drawing, drawing.reply)
    rescue Ai::OutOfService => error
      Rails.logger.error("Picture #{@picture.id} wasn't tried again, the AI account needs attention: #{error.message}")
      give_up("out_of_service")
    rescue Ai::Error => error
      Rails.logger.warn("Trying picture #{@picture.id} again failed: #{error.message}")
      give_up
    rescue StandardError
      give_up
      raise
    end

    private

      def store(drawing, reply)
        @picture.settle_retry!(@token) do
          if reply.refused?
            @picture.update!(retry_outcome: "refused")
          else
            drawing.attach(@picture, reply)
          end
        end
      end

      def give_up(outcome = "unreachable")
        @picture.reload.settle_retry!(@token) { @picture.update!(retry_outcome: outcome) }
      end
  end
end
