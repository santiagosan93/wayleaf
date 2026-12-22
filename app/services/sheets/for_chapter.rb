module Sheets
  class ForChapter
    def self.looks(chapter)
      subjects = chapter.book.subjects.joins(:first_chapter).where(chapters: { position: ..chapter.position })
      subjects.order(:id).filter_map { |subject| subject.look_for(chapter) }
    end
  end
end
