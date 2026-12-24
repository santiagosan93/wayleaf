module Packs
  class PicturePrompt
    NO_TEXT = "No text, letters, words, names, sound effects, speech bubbles, signs or labels anywhere in the picture.".freeze

    def initialize(pack, planned, looks, referenced)
      @pack = pack
      @planned = planned
      @looks = looks
      @referenced = referenced
    end

    def to_s
      coloring? ? coloring : scene
    end

    def nameless
      Sheets::Scrubber.new(@pack.chapter.book).call(to_s)
    end

    private

      def coloring?
        @planned["kind"] == "coloring"
      end

      def scene
        <<~PROMPT
          #{AgeRange.style(@pack.age_range)}
          One picture from a children's story. The moment: #{@planned['moment']}
          Show only this moment and what the story has shown so far. Nothing from later in the book.
          #{references}
          How each one looks:
          #{cards}
          #{NO_TEXT}
        PROMPT
      end

      def coloring
        <<~PROMPT
          A coloring page for children aged #{AgeRange.label(@pack.age_range)}: clean black line art on a plain white background,
          thick even outlines, no shading, no grey, no colour fill, big simple shapes that are easy to colour in.
          It must print well in black and white.
          The moment: #{@planned['moment']}
          #{references}
          How each one looks. There is no colour on this page, so draw each one so that its silhouette and its signature detail make it recognisable:
          #{cards}
          Draw no text at all, not even names: the names are added later by someone else.
        PROMPT
      end

      def references
        return "" if @referenced.empty?

        "The attached reference images show, in order: #{@referenced.map { |look| look.subject.name }.join(', ')}. " \
          "Draw each one exactly as in its reference image: same shapes, props and proportions#{coloring? ? '' : ', same colours'}."
      end

      def cards
        @looks.map { |look| Sheets::Prompt.card(look) }.join("\n")
      end
  end
end
