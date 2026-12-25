class Sheet < ApplicationRecord
  include InFlight

  belongs_to :look

  has_one_attached :image

  enum :status, { pending: "pending", drawn: "drawn", refused: "refused" }

  scope :finished, -> { where(status: %w[ drawn refused ]) }

  validates :age_range, inclusion: { in: AgeRange.keys }, uniqueness: { scope: :look_id }

  def self.unfinished_look_ids(looks, age_range)
    ids = looks.map(&:id).uniq
    ids - finished.where(look_id: ids, age_range: age_range).pluck(:look_id)
  end

  def finished?
    drawn? || refused?
  end
end
