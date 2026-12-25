class Look < ApplicationRecord
  belongs_to :subject
  belongs_to :from_chapter, class_name: "Chapter"
  has_many :sheets, dependent: :destroy

  scope :latest_by, lambda { |chapters|
    joins(:subject, :from_chapter)
      .joins("INNER JOIN chapters asked ON asked.book_id = subjects.book_id AND chapters.position <= asked.position")
      .where("asked.id IN (?)", Array(chapters).map(&:id))
      .select("DISTINCT ON (asked.id, looks.subject_id) looks.*, asked.id AS asked_chapter_id")
      .order("asked.id, looks.subject_id, chapters.position DESC")
  }

  validates :subject_id, uniqueness: { scope: :from_chapter_id }

  def sheet_for(age_range)
    sheets.find_or_create_by!(age_range: age_range)
  rescue ActiveRecord::RecordNotUnique
    sheets.find_by!(age_range: age_range)
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record.errors.of_kind?(:age_range, :taken)

    sheets.find_by!(age_range: age_range)
  end
end
