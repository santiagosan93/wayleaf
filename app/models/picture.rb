class Picture < ApplicationRecord
  KINDS = %w[ scene coloring ].freeze
  STALE_AFTER = 5.minutes

  belongs_to :chapter_pack

  has_one_attached :image

  enum :status, { pending: "pending", drawn: "drawn", refused: "refused" }

  scope :finished, -> { where(status: %w[ drawn refused ]) }

  validates :kind, inclusion: { in: KINDS }
  validates :position, presence: true, uniqueness: { scope: :chapter_pack_id }

  def finished?
    drawn? || refused?
  end

  def stale?
    pending? && updated_at < STALE_AFTER.ago
  end
end
