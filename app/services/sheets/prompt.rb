module Sheets
  class Prompt
    NO_TEXT = "No text, letters, words, sound effects or speech bubbles anywhere in the image.".freeze

    def self.card(look)
      design = look.design_card
      "#{look.subject.name}: #{design['build']}. Always has #{design['signature_colours']}. " \
        "Signature detail: #{design['signature_detail']}. #{design['book_description']}"
    end

    def initialize(look, age_range)
      @look = look
      @subject = look.subject
      @age_range = age_range
    end

    def to_s
      <<~PROMPT
        #{opening}
        #{AgeRange.style(@age_range)}
        #{self.class.card(@look)}
        #{NO_TEXT}
      PROMPT
    end

    def nameless
      Scrubber.new(@subject.book).call(to_s)
    end

    private

      def opening
        if @subject.character?
          "Character reference sheet. One character, drawn once: full body, front view, standing, plain white background."
        else
          "Reference sheet for #{@subject.book.title}. A clear establishing view of this one #{@subject.kind}, with no characters, plain background. " \
            "Draw it with no label, caption, sign or writing of any kind, and do not name it in the picture."
        end
      end
  end
end
