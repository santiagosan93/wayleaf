module Packs
  class ScenePrompt
    def initialize(pack, cast)
      @pack = pack
      @chapter = pack.chapter
      @cast = cast
    end

    def coloring?
      PlanScenes::COLORING_AGE_RANGES.include?(@pack.age_range)
    end

    def to_s
      <<~PROMPT
        You plan the pictures for one chapter of a children's read-aloud pack. A grown-up reads the book
        aloud to kids aged #{AgeRange.label(@pack.age_range)} (#{AgeRange.listeners(@pack.age_range)}). Return JSON.

        scenes: 3 to 5 pictures that each show one clear moment of THIS chapter, in the order the moments
        happen. Pick moments a child would enjoy looking at and talking about: a person doing something, a
        place with something going on. Several characters may share one picture. List in subject_keys every
        character, place and object the picture shows, using only the keys below. Never show or hint at
        anything that happens after this chapter, or at a subject or look the chapter has not shown.
        Nothing frightening: the picture must be gentle for this age.

        Mark as opening one or two scenes from the very beginning of the chapter. A grown-up shows them
        before reading so the kids can guess what is going on, so they must not give away anything that
        happens later in the chapter.
        #{coloring_instructions}
        The pictures have no text in them.

        Book: #{@chapter.book.title}

        Subjects in this chapter (use only these keys):
        #{subjects}

        Earlier chapters so far:
        #{@chapter.earlier_summaries}

        === CHAPTER #{@chapter.position}: #{@chapter.title} ===
        #{@chapter.text}
      PROMPT
    end

    private


      def coloring_instructions
        return "" unless coloring?

        "\ncoloring: one more moment for a black-and-white coloring page: simple, one to three characters, " \
          "big shapes. The characters' names are printed under it later, so it needs at least one character."
      end

      def subjects
        @cast.looks.map do |look|
          design = look.design_card
          "- #{look.subject.key} (#{look.subject.kind}): #{look.subject.name}. #{design['build']}; #{design['signature_colours']}; #{design['signature_detail']}"
        end.join("\n")
      end
  end
end
