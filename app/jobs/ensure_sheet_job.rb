class EnsureSheetJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS
  discard_on ActiveRecord::RecordNotFound

  def perform(look_id, age_range)
    Sheets::Draw.call(Look.find(look_id), age_range)
  end
end
