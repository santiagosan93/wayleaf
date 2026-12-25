module Sheets
  class ForChapter
    def self.subject_keys(chapter)
      analysis = chapter.analysis.to_h
      listed = Array(analysis["subjects_present"])
      introduced_or_changed = analysis.values_at("new_subjects", "look_changes").flatten.compact.pluck("key")
      (listed + introduced_or_changed).uniq
    end

    def self.looks(chapter)
      looks_by_chapter([ chapter ]).fetch(chapter.id)
    end

    def self.looks_by_chapter(chapters)
      return {} if chapters.empty?

      keys = chapters.to_h { |chapter| [ chapter.id, subject_keys(chapter) ] }
      found = Look.latest_by(chapters).where(subjects: { key: keys.values.flatten.uniq }).preload(:subject).group_by(&:asked_chapter_id)

      keys.to_h do |chapter_id, present|
        [ chapter_id, found.fetch(chapter_id, []).select { |look| present.include?(look.subject.key) } ]
      end
    end
  end
end
