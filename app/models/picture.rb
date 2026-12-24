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
    queue_retry if with_lock { claim_retry }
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

  private

    def claim_retry
      return if !refused? || being_retried?

      update!(retry_token: SecureRandom.uuid, retry_started_at: Time.current, retry_outcome: nil)
    end

    def queue_retry
      RetryPictureJob.perform_later(id, retry_token)
    rescue StandardError
      self.class.where(id: id, retry_token: retry_token).update_all(NO_RETRY)
      raise
    end
end
