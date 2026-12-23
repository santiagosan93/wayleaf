class EnsurePictureJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS
  discard_on ActiveRecord::RecordNotFound

  def perform(pack_id, position)
    Packs::DrawPicture.call(ChapterPack.find(pack_id), position)
  end
end
