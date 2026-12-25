module Sheets
  class ForChapter
    def self.subject_keys(chapter)
      analysis = chapter.analysis.to_h
      listed = Array(analysis["subjects_present"])
      introduced_or_changed = analysis.values_at("new_subjects", "look_changes").flatten.compact.pluck("key")
      (listed + introduced_or_changed).uniq
    end

    def self.looks(chapter)
      subjects = chapter.book.subjects.where(key: subject_keys(chapter))
      Look.latest_by(chapter).where(subject: subjects).preload(:subject).to_a
    end
  end
end
