class Look < ApplicationRecord
  belongs_to :subject
  belongs_to :from_chapter, class_name: "Chapter"
  has_many :sheets, dependent: :destroy

  validates :subject_id, uniqueness: { scope: :from_chapter_id }
end
