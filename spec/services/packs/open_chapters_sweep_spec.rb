require "rails_helper"

RSpec.describe "Which chapters are open, over every mix of pack states in a book of three chapters" do
  all_sections = ActivitySection.keys
  without_play = all_sections - [ "play" ]

  packs = {
    missing: nil,
    making: { requested: all_sections, working: true },
    making_without_play: { requested: without_play, working: true },
    stopped: { requested: all_sections, working: true, stopped: true },
    stopped_before_play: { requested: all_sections, written: without_play, stopped: true },
    writing_play: { requested: all_sections, written: without_play, working: true },
    finished_without_play_and_not_marked: { requested: without_play, written: without_play },
    made_without_play: { requested: without_play, written: without_play, made: true },
    made: { requested: all_sections, written: all_sections, made: true }
  }

  mixes = (0..3).flat_map do |readable|
    packs.keys.repeated_permutation(readable).map { |mix| mix + [ :refused ] * (3 - readable) }
  end

  define_method(:made?) { |stored| %i[ finished_without_play_and_not_marked made_without_play made ].include?(stored) }

  define_method(:store_books) do
    uploader = create_grown_up
    book_ids = Book.insert_all!(mixes.map { |mix| { title: mix.join(", "), uploader_id: uploader.id } }).pluck("id")
    chapters = book_ids.product([ 1, 2, 3 ]).zip(mixes.flatten).map { |(book_id, position), stored| chapter_columns(book_id, position, stored) }
    with_packs = Chapter.insert_all!(chapters).pluck("id").zip(mixes.flatten.map { |stored| packs[stored] }).select(&:last)
    pack_ids = ChapterPack.insert_all!(with_packs.map { |chapter_id, pack| pack_columns(chapter_id, **pack) }).pluck("id")
    PackSection.insert_all!(pack_ids.zip(with_packs.map(&:last)).flat_map { |pack_id, pack| section_columns(pack_id, pack.fetch(:written, [])) })
    Book.where(id: book_ids).includes(:chapters).order(:id)
  end

  def chapter_columns(book_id, position, stored)
    { book_id: book_id, position: position, title: "Chapter #{position}", analysis_refused_at: (Time.current if stored == :refused) }
  end

  def pack_columns(chapter_id, requested:, written: nil, working: false, stopped: false, made: false)
    {
      chapter_id: chapter_id, age_range: "4_5", requested_sections: requested, scene_plan: ({ "scenes" => [] } if written),
      updated_at: working ? Time.current : 1.hour.ago, out_of_service_at: (Time.current if stopped), made_at: (Time.current if made)
    }
  end

  def section_columns(pack_id, written)
    written.map { |key| { chapter_pack_id: pack_id, key: key, status: "written" } }
  end

  def problem_with(shown, mix, answered)
    limited = shown.zip(mix).filter_map { |state, stored| state unless made?(stored) }
    being_made = limited.count(:making)
    waiting = limited.count { |state| Packs::Status::STARTABLE.include?(state) }

    return "the server answers #{answered}" if answered != shown
    return "a made chapter is locked" if shown.count(:locked) > limited.count(:locked)
    return "a chapter is locked with fewer than two open or being made" if limited.include?(:locked) && being_made + waiting < 2

    "more than two are open or being made" if waiting.positive? && being_made + waiting > 2
  end

  { "every section" => all_sections, "every section but Play" => without_play }.each do |name, sections|
    it "always leaves something to do, opens two at most, and tells the page and the server the same, for a group with #{name}" do
      group = ReadingGroup.new(age_range: "4_5", sections: sections)

      problems = store_books.zip(mixes).filter_map do |book, mix|
        shown = Packs::Status.for(group, book.chapters.to_a).values
        problem = problem_with(shown, mix, book.chapters.map { |chapter| Packs::Status.of(group, chapter) })
        [ problem, "#{mix} shows #{shown}" ] if problem
      end

      expect(problems).to be_empty, -> { problems.group_by(&:first).map { |problem, found| "#{found.size} of #{mixes.size} mixes: #{problem}, such as #{found.first.last}" }.join("\n") }
    end
  end
end
