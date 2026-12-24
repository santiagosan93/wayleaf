class Sheet < ApplicationRecord
  include InFlight

  belongs_to :look

  has_one_attached :image

  enum :status, { pending: "pending", drawn: "drawn", refused: "refused" }

  scope :finished, -> { where(status: %w[ drawn refused ]) }

  validates :age_range, inclusion: { in: AgeRange.keys }, uniqueness: { scope: :look_id }

  def finished?
    drawn? || refused?
  end
end
