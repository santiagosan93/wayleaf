class Chapter < ApplicationRecord
  FIRST_LINE_LENGTH = 120

  belongs_to :book, inverse_of: :chapters
  has_many :chapter_packs, dependent: :destroy

  validates :title, presence: true, length: { maximum: 200 }
  validates :position, presence: true, uniqueness: { scope: :book_id }

  def analysed?
    analyzed_at.present?
  end

  def analysis_refused?
    analysis_refused_at.present?
  end

  def analysis_finished?
    analysed? || analysis_refused?
  end

  def up_to_here
    book.chapters.where(position: ..position)
  end

  def last?
    !book.chapters.exists?(position: (position + 1)..)
  end

  def new_characters
    book.subjects.character.where(first_chapter_id: id).order(:id)
  end

  def earlier_summaries
    summaries = book.chapters.where(position: ...position).map { |chapter| "Chapter #{chapter.position}: #{chapter.analysis&.dig('summary')}" }
    summaries.join("\n").presence || "none yet"
  end

  def first_line
    paragraphs = text.split(/\n{2,}/).map(&:squish).reject(&:blank?)
    body = paragraphs.drop_while { |paragraph| title.squish.downcase.include?(paragraph.downcase) }
    (body.first || paragraphs.first).to_s.truncate(FIRST_LINE_LENGTH, separator: " ")
  end
end
