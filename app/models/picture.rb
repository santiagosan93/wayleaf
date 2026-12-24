class Picture < ApplicationRecord
  include InFlight

  KINDS = %w[ scene coloring ].freeze
  RETRY_FOR = 15.minutes
  NO_RETRY = { retry_token: nil, retry_started_at: nil }.freeze

  belongs_to :chapter_pack

  has_one_attached :image

  enum :status, { pending: "pending", drawn: "drawn", refused: "refused" }

  scope :finished, -> { where(status: %w[ drawn refused ]) }

  validates :kind, inclusion: { in: KINDS }
  validates :position, presence: true, uniqueness: { scope: :chapter_pack_id }

  def finished?
    drawn? || refused?
  end

  def being_retried?
    refused? && retry_token.present? && retry_started_at > RETRY_FOR.ago
  end

  def request_retry!
    token = SecureRandom.uuid
    claimed = self.class.refused.where(id: id).where("retry_token IS NULL OR retry_started_at < ?", RETRY_FOR.ago)
      .update_all(retry_token: token, retry_started_at: Time.current, retry_outcome: nil)
    RetryPictureJob.perform_later(id, token) if claimed == 1
  end

  def retry_held?(token)
    refused? && retry_token == token
  end

  def settle_retry!(token)
    with_lock do
      next unless retry_held?(token)

      yield
      update!(NO_RETRY)
    end
  end
end
