class EnsureChapterSheetsJob < ApplicationJob
  def perform(chapter_id, age_range)
    chapter = Chapter.find(chapter_id)
    EnsureChapterAnalysedJob.perform_now(chapter.id)

    Sheets::ForChapter.looks(chapter).each do |look|
      EnsureSheetJob.perform_later(look.id, age_range) unless look.sheets.finished.exists?(age_range: age_range)
    end
  end
end
