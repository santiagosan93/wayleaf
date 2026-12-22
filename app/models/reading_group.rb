class ReadingGroup < ApplicationRecord
  SCORE_MODE_LABELS = { "everyone" => "Everyone for themselves", "team" => "One team" }.freeze

  belongs_to :grown_up_book
  has_one :book, through: :grown_up_book

  enum :score_mode, { everyone: "everyone", team: "team" }, default: :everyone, validate: true

  attribute :sections, default: -> { ActivitySection.keys }

  validates :name, presence: true, length: { maximum: 60 }
  validates :age_range, inclusion: { in: AgeRange.keys }
  validate :sections_come_from_the_list

  def sections=(keys)
    super(Array(keys).map(&:to_s).compact_blank.uniq)
  end

  def age_range_label
    AgeRange.label(age_range)
  end

  def score_mode_label
    SCORE_MODE_LABELS.fetch(score_mode)
  end

  private

    def sections_come_from_the_list
      errors.add(:sections, "include something Wayleaf doesn't offer") unless (sections - ActivitySection.keys).empty?
    end
end
