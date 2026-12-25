class EnsureSheetJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS

  discard_on Ai::OutOfService do |job, error|
    look_id, age_range = job.arguments
    book_id = Subject.joins(:looks).where(looks: { id: look_id }).pick(:book_id)
    Packs::Outage.call(ChapterPack.of_book(book_id, age_range), error)
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(look_id, age_range)
    Sheets::Draw.call(Look.find(look_id), age_range)
  end
end
