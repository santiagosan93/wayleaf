module Packs
  class Outage
    def self.call(packs, error)
      packs.each do |pack|
        next unless pack.stop_for_outage!

        Rails.logger.error("[Packs::Outage] Stopped pack #{pack.id}, the AI account needs attention: #{error.message}")
        Broadcast.call(pack)
      rescue ActiveRecord::RecordNotFound
        next
      end
    end
  end
end
