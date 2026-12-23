class MakePackJob < ApplicationJob
  POLL_EVERY = 5.seconds
  MOST_POLLS = 240

  retry_on Ai::Error, wait: 30.seconds, attempts: 3 do |job, _error|
    pack = ChapterPack.find_by(id: job.arguments.first)
    pack&.stop_working!
    Packs::Broadcast.call(pack) if pack
  end

  discard_on ActiveRecord::RecordNotFound

  def perform(pack_id, sections, polls = 0)
    pack = ChapterPack.find(pack_id)

    case Packs::Make.call(pack, sections)
    when :waiting
      return self.class.set(wait: POLL_EVERY).perform_later(pack_id, sections, polls + 1) if polls < MOST_POLLS

      pack.stop_working!
      Packs::Broadcast.call(pack)
    when :done
      pack.stop_working!
      Packs::Broadcast.call(pack)
    when :refused
      Packs::Broadcast.call(pack)
    end
  end
end
