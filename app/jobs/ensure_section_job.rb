class EnsureSectionJob < ApplicationJob
  drop_once_removed ChapterPack

  retry_on Ai::Error, wait: 30.seconds, attempts: InFlight::MOST_ATTEMPTS

  discard_on Ai::OutOfService do |job, error|
    Packs::Outage.call(ChapterPack.where(id: job.arguments.first), error)
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(pack_id, key)
    pack = ChapterPack.find(pack_id)
    Packs::WriteSection.call(pack, key)
    Packs::Outage.show_progress(pack)
    Packs::ChapterLocks.record_made(pack)
  end
end
