class EnsureSheetJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: 3

  def perform(look_id, age_range)
    Sheets::Draw.call(Look.find(look_id), age_range)
  end
end
