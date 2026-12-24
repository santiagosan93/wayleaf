module Sheets
  class ForChapter
    def self.looks(chapter)
      analysis = chapter.analysis.to_h
      listed = Array(analysis["subjects_present"])
      introduced_or_changed = analysis.values_at("new_subjects", "look_changes").flatten.compact.pluck("key")

      subjects = chapter.book.subjects.where(key: (listed + introduced_or_changed).uniq)
      Look.latest_by(chapter).where(subject: subjects).preload(:subject).to_a
    end
  end
end
