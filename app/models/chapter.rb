class Chapter < ApplicationRecord
  FIRST_LINE_LENGTH = 120

  belongs_to :book, inverse_of: :chapters

  validates :title, presence: true, length: { maximum: 200 }
  validates :position, presence: true, uniqueness: { scope: :book_id }

  def first_line
    paragraphs = text.split(/\n{2,}/).map(&:squish).reject(&:blank?)
    body = paragraphs.drop_while { |paragraph| title.squish.downcase.include?(paragraph.downcase) }
    (body.first || paragraphs.first).to_s.truncate(FIRST_LINE_LENGTH, separator: " ")
  end

  def remove_and_renumber!
    transaction do
      destroy!
      book.chapters.where("position > ?", position).reorder(:position).each do |later|
        later.update!(position: later.position - 1)
      end
    end
  end
end
