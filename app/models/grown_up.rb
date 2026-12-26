class GrownUp < ApplicationRecord
  has_many :grown_up_books, dependent: :destroy
  has_many :books, through: :grown_up_books
  has_many :reading_groups, through: :grown_up_books

  OWNER_EMAIL = "santiagosan.osp@gmail.com"
  PAPER_SIZE_LABELS = { "a4" => "A4", "letter" => "US Letter" }.freeze
  LETTER_COUNTRIES = %w[ US CA MX PH CL CO VE GT CR DO PA SV PR ].freeze
  COUNTRY_OF_FIRST_LANGUAGE = /\A\s*[a-z]{2,3}(?:-[a-z]{4})?-([a-z]{2})\b/i

  enum :paper_size, { a4: "a4", letter: "letter" }, validate: true

  validates :google_uid, :email, presence: true

  def self.paper_size_for(languages)
    country = languages.to_s[COUNTRY_OF_FIRST_LANGUAGE, 1].to_s.upcase
    LETTER_COUNTRIES.include?(country) ? "letter" : "a4"
  end

  def self.allowed?(email)
    allowed = Rails.configuration.x.allowed_emails
    allowed == :everyone || allowed.include?(email.to_s.strip.downcase)
  end

  def self.from_omniauth(auth, languages: nil)
    grown_up = find_or_initialize_by(google_uid: auth.uid)
    grown_up.paper_size = paper_size_for(languages) if grown_up.new_record?
    grown_up.update!(email: auth.info.email, name: auth.info.name)
    grown_up
  end

  def shelve!(book)
    grown_up_books.find_or_create_by!(book: book)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    grown_up_books.find_by!(book: book)
  end

  def choose_paper_size(size, opened:)
    return :saved if size == opened

    update(paper_size: size) ? :saved : :invalid
  end

  def allowed?
    self.class.allowed?(email)
  end

  def owner?
    email.to_s.strip.downcase == OWNER_EMAIL
  end

  def paper_size_label
    PAPER_SIZE_LABELS.fetch(paper_size)
  end

  def initials
    source = name.presence || email
    source.split.first(2).map { |word| word[0].upcase }.join
  end
end
