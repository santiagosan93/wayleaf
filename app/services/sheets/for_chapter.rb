module Sheets
  class ForChapter
    def self.looks(chapter)
      analysis = chapter.analysis.to_h
      listed = Array(analysis["subjects_present"])
      introduced_or_changed = analysis.values_at("new_subjects", "look_changes").flatten.compact.pluck("key")

      subjects = chapter.book.subjects.where(key: (listed + introduced_or_changed).uniq)
      subjects.order(:id).filter_map { |subject| subject.look_for(chapter) }
    end
  end
end
