class GrownUp < ApplicationRecord
  has_many :grown_up_books, dependent: :destroy
  has_many :books, through: :grown_up_books

  enum :paper_size, { a4: "a4", letter: "letter" }

  validates :google_uid, :email, presence: true

  def self.from_omniauth(auth)
    grown_up = find_or_initialize_by(google_uid: auth.uid)
    grown_up.update!(email: auth.info.email, name: auth.info.name)
    grown_up
  end

  def initials
    source = name.presence || email
    source.split.first(2).map { |word| word[0].upcase }.join
  end
end
