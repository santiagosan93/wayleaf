module Packs
  class Broadcast
    def self.call(pack)
      chapter = pack.chapter
      groups = ReadingGroup.joins(:grown_up_book).where(grown_up_books: { book_id: chapter.book_id }, age_range: pack.age_range)

      groups.find_each do |group|
        Turbo::StreamsChannel.broadcast_replace_to(
          group, target: ActionView::RecordIdentifier.dom_id(chapter), partial: "reading_groups/chapter",
          locals: { reading_group: group, chapter: chapter, state: Status.for(group, group.book.chapters.to_a)[chapter.id] }
        )
      end
    end
  end
end
