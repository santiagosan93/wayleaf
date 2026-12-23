module Packs
  class SectionPrompt
    def initialize(pack, section_key, eligible)
      @pack = pack
      @chapter = pack.chapter
      @section = ActivitySection::ALL.find { |entry| entry.key == section_key }
      @eligible = eligible
    end

    def to_s
      <<~PROMPT
        You write one section of a printable read-aloud pack. A grown-up reads the book aloud, unchanged, to
        kids aged #{AgeRange.label(@pack.age_range)} (#{AgeRange.listeners(@pack.age_range)}). The pack gives short, playful activities
        that keep the kids inside the story. Return JSON.

        This section is "#{@section.label}". Write exactly one entry for each activity below, in the same
        order, and no others.

        Activities:
        #{activities}

        Rules:
        - Playful, never homework. No quizzes, comprehension questions, worksheets, word puzzles, fill-in
          or retell tasks. Every prompt must be answerable by any kid in their own way.
        - Talk prompts follow dialogic reading: lean on open-ended and distancing prompts ("What do you
          think is happening here?", "What would you do if a boy flew in your window?"). A completion
          prompt leaves the end of a sentence open. Recall is allowed only where an activity says so.
        - Keep it short and concrete, for listeners this age. Each part is a line or two.
        - parts: mark each part grown_up (what to say or do, and when) or kids (the few words that go on the
          kids' own page, such as a cue word or a short caption). Kids in this age range may not read, so
          keep kids parts tiny and let the grown-up parts carry the explanation.
        - cue_words: copy words from the chapter's text exactly as they appear there. A word that is not in
          the text is thrown away.
        - picture_positions: point at pictures by their position in the list below. A picture walk may use only
          opening pictures.
        - Spoilers: you are shown the book only up to the end of THIS chapter. Nothing you write may show,
          mention or hint at anything that happens after it, or at what a character later becomes. An
          activity that asks what happens next asks kids to imagine, and never hints at the answer.

        Book: #{@chapter.book.title}

        Pictures in this pack (position, moment):
        #{pictures}

        Characters who first appear in this chapter:
        #{new_characters}

        Earlier chapters so far:
        #{@chapter.earlier_summaries}

        === CHAPTER #{@chapter.position}: #{@chapter.title} ===
        === SECTION #{@section.key} ===
        #{@chapter.text}
      PROMPT
    end

    private


      def activities
        @eligible.map do |entry|
          "- #{entry.key}: #{entry.label} (#{entry.types.join(', ')}). #{entry.about}"
        end.join("\n")
      end

      def pictures
        lines = @pack.planned_pictures.map do |picture|
          label = picture["kind"] == "coloring" ? "coloring page" : (picture["opening"] ? "opening picture" : "scene")
          "- #{picture['position']} (#{label}): #{picture['moment']}"
        end

        lines.join("\n").presence || "none"
      end

      def new_characters
        subjects = @chapter.book.subjects.character.where(first_chapter_id: @chapter.id).order(:id)
        subjects.map { |subject| "- #{subject.name}" }.join("\n").presence || "none"
      end
  end
end
