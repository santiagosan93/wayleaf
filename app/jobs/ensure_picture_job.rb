class EnsurePictureJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS

  discard_on Ai::OutOfService do |job, error|
    Packs::Outage.call(ChapterPack.where(id: job.arguments.first), error)
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(pack_id, position)
    Packs::DrawPicture.call(ChapterPack.find(pack_id), position)
  end
end
