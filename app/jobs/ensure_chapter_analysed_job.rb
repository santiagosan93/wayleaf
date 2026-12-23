class EnsureChapterAnalysedJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: 3
  discard_on ActiveRecord::RecordNotFound

  def perform(chapter_id)
    Analysis::AnalyseThrough.call(Chapter.find(chapter_id))
  end
end
