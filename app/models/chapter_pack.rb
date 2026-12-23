class ChapterPack < ApplicationRecord
  WORKING_FOR = 5.minutes

  belongs_to :chapter
  has_many :pictures, -> { order(:position) }, dependent: :destroy
  has_many :pack_sections, dependent: :destroy

  validates :age_range, inclusion: { in: AgeRange.keys }, uniqueness: { scope: :chapter_id }

  def self.for(chapter, age_range)
    find_or_create_by!(chapter: chapter, age_range: age_range)
  rescue ActiveRecord::RecordNotUnique
    find_by!(chapter: chapter, age_range: age_range)
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record.errors.of_kind?(:age_range, :taken)

    find_by!(chapter: chapter, age_range: age_range)
  end

  def planned?
    scene_plan.present?
  end

  def planned_pictures
    return [] unless planned?

    scene_plan.fetch("scenes").map { |scene| scene.merge("kind" => "scene") } + Array(scene_plan["coloring"]&.merge("kind" => "coloring"))
  end

  def pictures_finished?
    planned? && planned_pictures.all? { |planned| pictures.any? { |picture| picture.position == planned["position"] && picture.finished? } }
  end

  def sections_finished?(keys)
    keys.all? { |key| pack_sections.any? { |section| section.key == key && section.finished? } }
  end

  def ready_for?(keys)
    pictures_finished? && sections_finished?(keys)
  end

  def being_worked_on?
    updated_at > WORKING_FOR.ago
  end

  def state_for(keys)
    return :ready if ready_for?(keys)

    being_worked_on? ? :making : :missing
  end
end
