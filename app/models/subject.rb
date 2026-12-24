class Subject < ApplicationRecord
  belongs_to :book
  belongs_to :first_chapter, class_name: "Chapter"
  has_many :looks, dependent: :destroy

  enum :kind, { character: "character", place: "place", object: "object" }

  validates :key, :name, presence: true
  validates :key, uniqueness: { scope: :book_id }
end
