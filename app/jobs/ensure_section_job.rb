class EnsureSectionJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS
  discard_on ActiveRecord::RecordNotFound

  def perform(pack_id, key)
    Packs::WriteSection.call(ChapterPack.find(pack_id), key)
  end
end
