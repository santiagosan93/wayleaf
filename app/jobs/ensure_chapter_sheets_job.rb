class EnsureChapterSheetsJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(chapter_id, age_range)
    chapter = Chapter.find(chapter_id)
    return :analysis_refused if Analysis::AnalyseThrough.call(chapter) == :refused

    looks = Sheets::ForChapter.looks(chapter.reload)
    finished = Sheet.finished.where(look: looks, age_range: age_range).pluck(:look_id)
    (looks.map(&:id) - finished).each { |look_id| EnsureSheetJob.perform_later(look_id, age_range) }

    :enqueued
  end
end
