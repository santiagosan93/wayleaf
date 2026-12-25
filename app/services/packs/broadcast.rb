module Packs
  class Broadcast
    def self.picture(picture)
      pack = picture.chapter_pack
      chapter = pack.chapter
      groups = ReadingGroup.joins(:grown_up_book).where(grown_up_books: { book_id: chapter.book_id }, age_range: pack.age_range)

      groups.includes(:left_out_pictures).find_each do |group|
        card = Preview.new(group, pack).card(picture.id)
        next unless card

        Turbo::StreamsChannel.broadcast_replace_to(
          [ group, :pack ], target: ActionView::RecordIdentifier.dom_id(card.picture), partial: "packs/card",
          locals: { reading_group: group, card: card }
        )
      end
    end

    def self.call(pack, only: nil, step: nil)
      chapter = pack.chapter
      groups = ReadingGroup.joins(:grown_up_book).where(grown_up_books: { book_id: chapter.book_id }, age_range: pack.age_range)

      status = Status.new(chapter, pack.age_range)

      groups.find_each do |group|
        state = status.state_for(group.sections)
        next if only && state != only

        step ||= Steps.of(chapter, pack.age_range) if state == :making

        Turbo::StreamsChannel.broadcast_replace_to(
          group, target: ActionView::RecordIdentifier.dom_id(chapter), partial: "reading_groups/chapter",
          locals: { reading_group: group, chapter: chapter, state: state, step: step }
        )
      end
    end
  end
end
