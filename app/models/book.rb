class Book < ApplicationRecord
  CLASSIC_GUTENBERG_IDS = [ 16, 55, 11, 113, 120, 236, 289 ].freeze

  belongs_to :uploader, class_name: "GrownUp"
  has_many :grown_up_books, dependent: :destroy
  has_many :subjects, dependent: :destroy
  has_many :chapters, -> { order(:position) }, dependent: :destroy, inverse_of: :book

  has_one_attached :cover, dependent: :purge_later
  has_one_attached :source_file, dependent: :purge_later

  validates :title, presence: true, length: { maximum: 200 }
  validates :author, length: { maximum: 200 }
  validates :gutenberg_id, uniqueness: true, allow_nil: true

  scope :catalog, -> { where.not(gutenberg_id: nil).or(where(public: true)) }
  scope :approved, -> { where.not(chapters_approved_at: nil) }

  def self.search(words)
    pattern = "%#{sanitize_sql_like(words.to_s.squish)}%"
    where("books.title ILIKE :pattern OR books.author ILIKE :pattern", pattern: pattern)
  end

  def self.classics
    approved.catalog.where(gutenberg_id: CLASSIC_GUTENBERG_IDS).with_attached_cover.sort_by { |book| CLASSIC_GUTENBERG_IDS.index(book.gutenberg_id) }
  end

  def in_catalog?
    gutenberg_id.present? || public?
  end

  def publish!
    update!(public: true) unless in_catalog?
  end

  def chapters_approved?
    chapters_approved_at.present?
  end

  def approve_chapters!(removing: [], shown: [])
    with_lock do
      next approved_list_outcome(removing: removing, shown: shown) if chapters_approved?

      kept = chapters.where.not(id: removing).to_a
      next :nothing_left if kept.empty?

      chapters.where(id: removing).delete_all

      kept.each.with_index(1) do |chapter, position|
        chapter.update!(position: position) unless chapter.position == position
      end

      update!(chapters_approved_at: Time.current)
      :approved
    end
  rescue ActiveRecord::RecordNotFound
    :removed
  end

  def discard_if_unused!
    destroy! unless in_catalog? || grown_up_books.exists?
  end

  private

    def approved_list_outcome(removing:, shown:)
      return :approved_by_someone_else if shown.empty?

      wanted = shown.map(&:to_s) - removing.map(&:to_s)
      wanted.to_set == chapters.pluck(:id).map(&:to_s).to_set ? :already_approved : :approved_by_someone_else
    end
end
