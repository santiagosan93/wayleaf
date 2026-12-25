class EnsureChapterSheetsJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(chapter_id, age_range)
    chapter = Chapter.find(chapter_id)
    return :analysis_refused if Analysis::AnalyseThrough.call(chapter) == :refused

    looks = Sheets::ForChapter.looks(chapter.reload)
    Sheet.unfinished_look_ids(looks, age_range).each { |look_id| EnsureSheetJob.perform_later(look_id, age_range) }

    :enqueued
  end
end
