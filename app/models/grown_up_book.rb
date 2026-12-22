class GrownUpBook < ApplicationRecord
  belongs_to :grown_up
  belongs_to :book
  has_many :reading_groups, -> { order(:created_at) }, dependent: :destroy, inverse_of: :grown_up_book

  validates :book_id, uniqueness: { scope: :grown_up_id }

  def remove!
    book.with_lock do
      destroy!
      book.discard_if_unused!
    end
  end
end
