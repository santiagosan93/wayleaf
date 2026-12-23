class PackSection < ApplicationRecord
  STALE_AFTER = 5.minutes

  belongs_to :chapter_pack

  enum :status, { pending: "pending", written: "written", refused: "refused" }

  scope :finished, -> { where(status: %w[ written refused ]) }

  validates :key, inclusion: { in: ActivitySection.keys }, uniqueness: { scope: :chapter_pack_id }

  def finished?
    written? || refused?
  end

  def stale?
    pending? && updated_at < STALE_AFTER.ago
  end
end
