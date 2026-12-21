class GrownUp < ApplicationRecord
  enum :paper_size, { a4: "a4", letter: "letter" }

  validates :google_uid, :email, presence: true

  def self.from_omniauth(auth)
    find_or_initialize_by(google_uid: auth.uid).tap do |grown_up|
      grown_up.update!(email: auth.info.email, name: auth.info.name)
    end
  end

  def initials
    source = name.presence || email
    source.split.first(2).map { |word| word[0].upcase }.join
  end
end
