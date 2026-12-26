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
      row(pack.chapter, pack.age_range, step: step)
    end

    def self.row(chapter, age_range, step: nil)
      status = Status.new(chapter, age_range)

      groups_of(chapter, age_range).find_each do |group|
        state = status.state_for(group.sections)
        step ||= Steps.of(chapter, age_range) if state == :making

        Turbo::StreamsChannel.broadcast_replace_to(
          group, target: ActionView::RecordIdentifier.dom_id(chapter), partial: "reading_groups/chapter",
          locals: { reading_group: group, chapter: chapter, state: state, step: step, outage_reason: status.outage_reason }
        )
      end
    end

    def self.groups_of(chapter, age_range)
      ReadingGroup.joins(:grown_up_book).where(grown_up_books: { book_id: chapter.book_id }, age_range: age_range)
    end

    private_class_method :groups_of
  end
end
