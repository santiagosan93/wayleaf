class MakePackJob < ApplicationJob
  POLL_EVERY = 5.seconds
  MOST_POLLS = 240

  drop_once_removed ChapterPack

  retry_on Ai::Error, wait: 30.seconds, attempts: 3 do |job, _error|
    pack = ChapterPack.find_by(id: job.arguments.first)
    pack&.stop_working!
    Packs::Broadcast.call(pack) if pack
  end

  discard_on Ai::OutOfService do |job, error|
    Packs::Outage.call(ChapterPack.where(id: job.arguments.first), error)
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(pack_id, polls = 0, shown_step = nil)
    pack = ChapterPack.find(pack_id)
    progress = Packs::Progress.new(pack, shown_step)

    case Packs::Make.call(pack, progress)
    when :done
      pack.stop_working_if_finished! ? finish(pack) : poll_again(pack, polls, progress.shown)
    when :waiting
      poll_again(pack, polls, progress.shown)
    when :refused
      Packs::Broadcast.call(pack)
    end
  end

  private

    def finish(pack)
      Packs::ChapterLocks.record_made(pack)
      Packs::Broadcast.call(pack)
    end

    def poll_again(pack, polls, shown_step)
      return self.class.set(wait: POLL_EVERY).perform_later(pack.id, polls + 1, shown_step) if polls < MOST_POLLS

      pack.stop_working!
      Packs::Broadcast.call(pack)
    end
end
