module InFlight
  extend ActiveSupport::Concern

  IN_FLIGHT_FOR = 5.minutes
  MOST_ATTEMPTS = 3

  def stale?
    pending? && updated_at < IN_FLIGHT_FOR.ago
  end

  def answer_once(ask)
    super(-> { attempt(ask) }) { |answer| answer == :out_of_attempts ? refused! : yield(answer) }
  end

  private

    def attempt(ask)
      return :out_of_attempts if attempts >= MOST_ATTEMPTS

      increment!(:attempts)
      ask.call
    rescue Ai::OutOfService
      update_columns(attempts: attempts - 1, updated_at: (IN_FLIGHT_FOR + 1.second).ago)
      raise
    rescue Ai::Unavailable
      decrement!(:attempts)
      raise
    rescue Ai::Error
      attempts >= MOST_ATTEMPTS ? :out_of_attempts : raise
    end
end
