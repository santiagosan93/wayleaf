class EnsureChapterAnalysedJob < ApplicationJob
  retry_on Ai::Error, wait: 30.seconds, attempts: 3

  def perform(chapter_id)
    chapter = Chapter.find(chapter_id)

    chapter.up_to_here.reorder(:position).each do |earlier_or_same|
      Analysis::AnalyseChapter.call(earlier_or_same)
    end
  end
end
