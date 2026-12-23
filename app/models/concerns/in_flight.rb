module InFlight
  extend ActiveSupport::Concern

  IN_FLIGHT_FOR = 5.minutes

  def stale?
    pending? && updated_at < IN_FLIGHT_FOR.ago
  end
end
