class EnsureSheetJob < ApplicationJob
  drop_once_removed Look

  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS

  discard_on Ai::OutOfService do |job, error|
    look = Look.find_by(id: job.arguments.first)
    Packs::Outage.call(ChapterPack.waiting_for_sheet(look, job.arguments.second), error) if look
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(look_id, age_range)
    Sheets::Draw.call(Look.find(look_id), age_range)
  end
end
