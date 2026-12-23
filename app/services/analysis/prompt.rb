module Analysis
  class Prompt
    INSTRUCTIONS = <<~PROMPT
      You are preparing illustrations for a children's reading companion. A grown-up reads the book aloud;
      the pictures help kids picture the story. You are shown one chapter, plus what earlier chapters
      already established. Return JSON.

      new_subjects: every character, place or object that appears on the page in THIS chapter and is not
      in the known subjects list. Characters are people and animals; a group counts as one character.
      Places are settings that come back across scenes, such as a home or a road. Objects are important
      things such as a vehicle or a magic item. Base looks on what the book says in this chapter. Where
      the book is silent, invent a design that fits it. Give each subject signature colours and a
      signature detail distinct from every other subject's, because kids recognise subjects by colour
      and silhouette rather than by face. Never describe anything that only happens in later chapters.

      A design card describes only what the book has shown by the end of THIS chapter. A place that is
      only mentioned or glimpsed gets only the features the book has given so far, never what you know
      from the rest of the book (an island named but not yet reached has no ship, no cove and no
      hideout). Do not fill a gap with something the book reveals later.

      A subject first met in disguise, from far away or under a vague description (a fairy that is
      only a darting light, a stranger in a cloak) is designed exactly as it appears in THIS chapter:
      the light stays a light, the stranger stays cloaked. Never design it as what it later turns out
      to be. When the book shows its true form in a later chapter, that is a look change there.

      A design card never includes text: no sign, label, caption, name, lettering or writing on any
      subject. Pictures of places and objects are drawn without a single word on them.

      look_changes: only for a known subject whose appearance changes in this chapter (new costume, a
      house painted another colour). Leave it empty otherwise.

      subjects_present: the key of every subject that appears on the page in THIS chapter, known or new,
      including each one you list in new_subjects or look_changes. A known subject that appears again goes
      here and never in new_subjects. Leave out a subject the chapter only mentions in passing or that is
      absent from it.

      Use a new key only for a new subject.
    PROMPT

    def initialize(chapter)
      @chapter = chapter
    end

    def to_s
      <<~PROMPT
        #{INSTRUCTIONS}
        Book: #{@chapter.book.title}

        Known subjects:
        #{known_subjects}

        Earlier chapters so far:
        #{earlier_summaries}

        === CHAPTER #{@chapter.position}: #{@chapter.title} ===
        #{@chapter.text}
      PROMPT
    end

    def known_keys
      known.map(&:key)
    end

    private

      def earlier
        @earlier ||= @chapter.book.chapters.where(position: ...@chapter.position)
      end

      def known
        @known ||= @chapter.book.subjects.where(first_chapter_id: earlier.select(:id)).order(:id).to_a
      end

      def known_subjects
        known.map { |subject| "- #{subject.key} (#{subject.kind}): #{subject.name}" }.join("\n").presence || "none yet"
      end

      def earlier_summaries
        earlier.map { |chapter| "Chapter #{chapter.position}: #{chapter.analysis&.dig('summary')}" }.join("\n").presence || "none yet"
      end
  end
end
