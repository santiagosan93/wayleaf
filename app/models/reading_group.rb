class ReadingGroup < ApplicationRecord
  SCORE_MODE_LABELS = { "everyone" => "Everyone for themselves", "team" => "One team" }.freeze
  SCORE_MODE_HINTS = {
    "everyone" => "Each kid keeps their own score. The most points at the end of the chapter wins.",
    "team" => "Every point goes into one shared score. Reach the chapter's target together and everyone wins."
  }.freeze
  CHOSEN_ON_CREATE = %w[ name age_range score_mode sections ].freeze

  belongs_to :grown_up_book
  has_one :book, through: :grown_up_book
  has_many :left_out_pictures

  enum :score_mode, { everyone: "everyone", team: "team" }, default: :everyone, validate: { message: "isn't one of the two choices" }

  attribute :sections, default: -> { ActivitySection.keys }
  attribute :creation_token, default: -> { SecureRandom.uuid }

  validates :name, presence: true, length: { maximum: 60 }
  validates :creation_token, presence: true
  validate :age_range_is_chosen
  validate :sections_come_from_the_list

  def sections=(keys)
    given = Array(keys).map(&:to_s).compact_blank.uniq
    super((ActivitySection.keys & given) + (given - ActivitySection.keys))
  end

  def set_section!(key, on)
    return :unknown_section unless ActivitySection.keys.include?(key)

    with_lock do
      self.sections = on ? sections | [ key ] : sections - [ key ]
      update_columns(sections: sections, updated_at: Time.current)
    end

    :saved
  rescue ActiveRecord::RecordNotFound
    :removed
  end

  def remove!
    with_lock { destroy! }
    :removed
  rescue ActiveRecord::RecordNotFound
    :already_removed
  end

  def revise(attributes, opened:)
    wanted = attributes.to_h

    with_lock do
      self.sections = sections_after(wanted.delete("sections"), opened.fetch("sections", sections)) if wanted.key?("sections")
      changed = wanted.reject { |field, value| opened.fetch(field, self[field]) == value }
      clashing = changed.any? { |field, value| ![ opened.fetch(field, self[field]), value ].include?(self[field]) }
      assign_attributes(changed)
      next :clashed if clashing

      save ? :saved : :invalid
    end
  rescue ActiveRecord::RecordNotFound
    :removed
  end

  def leave_out!(picture)
    change_pictures { LeftOutPicture.insert({ reading_group_id: id, picture_id: picture.id }, unique_by: %i[ reading_group_id picture_id ]) }
  end

  def put_back!(picture)
    change_pictures { LeftOutPicture.where(reading_group_id: id, picture_id: picture.id).delete_all }
  end

  def revise_left_out!(pictures, ticked:, shown:)
    pictures.each do |picture|
      wanted = ticked.include?(picture.id.to_s)
      next if wanted == shown.include?(picture.id.to_s)

      outcome = wanted ? leave_out!(picture) : put_back!(picture)
      return outcome if outcome == :removed
    end

    :saved
  end

  def left_out_ids
    left_out_pictures.pluck(:picture_id).to_set
  end

  def pack_pictures
    Picture.joins(chapter_pack: :chapter).where(chapter_packs: { age_range: age_range }, chapters: { book_id: grown_up_book.book_id })
  end

  def age_range_label
    AgeRange.label(age_range)
  end

  def score_mode_label
    SCORE_MODE_LABELS.fetch(score_mode)
  end

  private

    def change_pictures
      with_lock { yield }
      :saved
    rescue ActiveRecord::RecordNotFound, ActiveRecord::InvalidForeignKey
      :removed
    end

    def sections_after(ticked, shown)
      (sections | (ticked - shown)) - (shown - ticked)
    end

    def age_range_is_chosen
      errors.add(:base, "Choose an age range.") unless AgeRange.keys.include?(age_range)
    end

    def sections_come_from_the_list
      errors.add(:sections, "can only be ones Wayleaf offers") unless (sections - ActivitySection.keys).empty?
    end
end
