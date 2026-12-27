class ChapterPack < ApplicationRecord
  WORKING_FOR = 6.minutes

  belongs_to :chapter
  has_many :pictures, -> { order(:position) }, dependent: :destroy
  has_many :pack_sections, dependent: :destroy

  validates :age_range, inclusion: { in: AgeRange.keys }, uniqueness: { scope: :chapter_id }

  scope :planned, -> { where.not(scene_plan: nil) }
  scope :made, -> { where.not(made_at: nil) }

  def self.for(chapter, age_range)
    now = Time.current
    insert({ chapter_id: chapter.id, age_range: age_range, created_at: now, updated_at: (WORKING_FOR + 1.second).ago }, unique_by: %i[ chapter_id age_range ])
    find_by!(chapter_id: chapter.id, age_range: age_range)
  end

  def self.waiting_for_sheet(look, age_range)
    unplanned = where(scene_plan: nil, age_range: age_range, out_of_service_at: nil, updated_at: WORKING_FOR.ago.., chapter: Chapter.where(book_id: look.subject.book_id))
    showing = unplanned.includes(:chapter).select { |pack| Sheets::ForChapter.subject_keys(pack.chapter).include?(look.subject.key) }
    showing.select { |pack| Sheets::ForChapter.looks(pack.chapter).include?(look) }
  end

  def picture_for(planned)
    pictures.find_or_create_by!(position: planned["position"]) do |picture|
      picture.kind = planned["kind"]
      picture.plan = planned.except("kind")
    end
  rescue ActiveRecord::RecordNotUnique
    pictures.find_by!(position: planned["position"])
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record.errors.of_kind?(:position, :taken)

    pictures.find_by!(position: planned["position"])
  end

  def section_for(key)
    pack_sections.find_or_create_by!(key: key)
  rescue ActiveRecord::RecordNotUnique
    pack_sections.find_by!(key: key)
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record.errors.of_kind?(:key, :taken)

    pack_sections.find_by!(key: key)
  end

  def planned?
    scene_plan.present?
  end

  def planned_pictures
    return [] unless planned?

    scenes = scene_plan.fetch("scenes").map { |scene| scene.merge("kind" => "scene") }
    scenes + [ scene_plan["coloring"]&.merge("kind" => "coloring") ].compact
  end

  def scene_pictures(opening: false)
    scenes = planned_pictures.select { |picture| picture["kind"] == "scene" }
    opening ? scenes.select { |picture| picture["opening"] } : scenes
  end

  def pictures_finished?
    planned? && (planned_positions - finished_picture_positions).empty?
  end

  def sections_finished?(keys)
    (keys - finished_section_keys).empty?
  end

  def ready_for?(keys)
    pictures_finished? && sections_finished?(keys)
  end

  def finished?
    ready_for?(requested_sections)
  end

  def request_sections!(keys)
    mark_made_if_finished
    update_columns(requested_sections: ActivitySection.keys & (requested_sections | keys))
  end

  def made?
    made_at.present?
  end

  def record_made!
    with_lock { mark_made_if_finished }
  end

  def being_worked_on?
    updated_at > WORKING_FOR.ago
  end

  def being_made?
    being_worked_on? && !out_of_service?
  end

  def keep_working!
    update_columns(updated_at: Time.current)
  end

  def start_working!
    update_columns(updated_at: Time.current, out_of_service_at: nil, out_of_service_reason: nil)
  end

  def stop_for_outage!(reason)
    with_lock do
      next false unless being_made?

      update_columns(out_of_service_at: Time.current, out_of_service_reason: reason)
      true
    end
  end

  def out_of_service?
    out_of_service_at.present?
  end

  def stop_working!
    update_columns(updated_at: (WORKING_FOR + 1.second).ago)
  end

  def stop_working_if_finished!
    with_lock do
      next false unless finished?

      stop_working!
      true
    end
  end

  def state_for(keys)
    return :ready if ready_for?(keys)

    return :missing unless requested?(keys)
    return :out_of_service if out_of_service?

    being_worked_on? ? :making : :missing
  end

  private

    def mark_made_if_finished
      return false if made? || !finished?

      update_columns(made_at: Time.current)
    end

    def requested?(keys)
      (keys - requested_sections).empty?
    end

    def planned_positions
      planned_pictures.map { |planned| planned["position"] }
    end

    def finished_picture_positions
      pictures.select(&:finished?).map(&:position)
    end

    def finished_section_keys
      pack_sections.select(&:finished?).map(&:key)
    end
end
