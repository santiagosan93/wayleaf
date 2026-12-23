class EnsureChapterSheetsJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(chapter_id, age_range)
    chapter = Chapter.find(chapter_id)
    return :analysis_refused if Analysis::AnalyseThrough.call(chapter) == :refused

    Sheets::ForChapter.looks(chapter.reload).each do |look|
      EnsureSheetJob.perform_later(look.id, age_range) unless look.sheets.finished.exists?(age_range: age_range)
    end

    :enqueued
  end
end
