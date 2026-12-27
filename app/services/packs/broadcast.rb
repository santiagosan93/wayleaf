module Packs
  class Broadcast
    def self.picture(picture)
      pack = picture.chapter_pack

      groups_of(pack.chapter, pack.age_range).includes(:left_out_pictures).find_each do |group|
        card = Preview.new(group, pack).card(picture.id)
        next unless card

        Turbo::StreamsChannel.broadcast_replace_to(
          [ group, :pack ], target: ActionView::RecordIdentifier.dom_id(card.picture), partial: "packs/card",
          locals: { reading_group: group, card: card }
        )
      end
    end

    def self.call(pack, step: nil)
      status = Status.around(pack)

      rows(pack, status, step: step) do |sections|
        moved = pack.made? ? [] : status.locks_for(sections).moved_by(pack.chapter_id)
        [ pack.chapter_id ] | moved
      end
    end

    def self.opened_by(pack, before)
      status = Status.around(pack)

      rows(pack, status) { |sections| status.locks_for(sections).open - before.locks_for(sections, until_marked: true).open }
    end

    def self.rows(pack, status, step: nil)
      changed = groups_of(pack.chapter, pack.age_range).to_h { |group| [ group, yield(group.sections) ] }
      chapters = Chapter.where(id: changed.values.flatten.uniq).order(:position).to_a

      changed.each do |group, chapter_ids|
        states = status.states_for(group.sections)

        chapters.select { |chapter| chapter_ids.include?(chapter.id) }.each do |chapter|
          state = states[chapter.id]
          next if state == :making && chapter.id != pack.chapter_id

          step ||= Steps.of(chapter, pack.age_range) if state == :making
          row(group, chapter, state, step: step, outage_reason: status.outage_reason(chapter.id))
        end
      end
    end

    def self.row(group, chapter, state, step:, outage_reason:)
      Turbo::StreamsChannel.broadcast_replace_to(
        group, target: ActionView::RecordIdentifier.dom_id(chapter), partial: "reading_groups/chapter",
        locals: { reading_group: group, chapter: chapter, state: state, step: step, outage_reason: outage_reason }
      )
    end

    def self.groups_of(chapter, age_range)
      ReadingGroup.joins(:grown_up_book).where(grown_up_books: { book_id: chapter.book_id }, age_range: age_range)
    end

    private_class_method :rows, :row, :groups_of
  end
end
