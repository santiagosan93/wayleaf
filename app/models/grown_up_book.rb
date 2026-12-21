class GrownUpBook < ApplicationRecord
  belongs_to :grown_up
  belongs_to :book

  validates :book_id, uniqueness: { scope: :grown_up_id }
end
