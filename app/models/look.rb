class Look < ApplicationRecord
  belongs_to :subject
  belongs_to :from_chapter, class_name: "Chapter"
  has_many :sheets, dependent: :destroy

  scope :latest_by, lambda { |chapter|
    joins(:from_chapter).where(chapters: { position: ..chapter.position })
      .select("DISTINCT ON (looks.subject_id) looks.*").order("looks.subject_id, chapters.position DESC")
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
