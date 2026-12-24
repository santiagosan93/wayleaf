module Packs
  class Scoring
    Paragraph = Data.define(:heading, :text, :tally, :target)

    SHARES = { "4_5" => 0.5, "6_7" => 0.6, "8_10" => 0.7, "11_13" => 0.8 }.freeze
    STEP = 5
    ONCE = %w[ listening_bingo counting_a_word word_of_the_chapter ].freeze

    def initialize(chapter_text, age_range)
      @chapter_text = plain(chapter_text)
      @age_range = age_range
    end

    def paragraph(activities, score_mode)
      scored = activities.select { |activity| activity["points"].positive? }
      return if scored.empty?

      score_mode == "team" ? team(scored) : everyone
    end

    def available(activities)
      activities.sum { |activity| activity["points"] * times(activity) }
    end

    def target(activities)
      possible = available(activities)
      stepped = (possible * SHARES.fetch(@age_range) / STEP).floor * STEP
      [ stepped, [ STEP, possible ].min ].max
    end

    private

      def everyone
        Paragraph.new(
          heading: "Scoring: everyone for themselves",
          text: "Each kid keeps their own score. Every time a kid joins in on an activity that shows points, add those points to that kid's score. " \
                "The kid with the most points at the end of the chapter wins it.",
          tally: "Scores: ______________________________",
          target: nil
        )
      end

      def team(activities)
        goal = target(activities)

        Paragraph.new(
          heading: "Scoring: one team, target #{goal} points",
          text: "Everyone plays as one team. Each kid earns points by joining in themselves, and every point goes into one shared score. " \
                "When the team reaches #{goal} points before the chapter ends, everyone wins together.",
          tally: "Team score: ______________________________",
          target: goal
        )
      end

      def times(activity)
        words = activity["cue_words"]
        return 1 if words.empty? || ONCE.include?(activity["key"])

        [ words.sum { |word| count(word) }, 1 ].max
      end

      def count(word)
        pattern = plain(word).split.map { |part| Regexp.escape(part) }.join("\\s+")
        @chapter_text.scan(/(?<![[:alnum:]])#{pattern}(?![[:alnum:]])/i).size
      end

      def plain(text)
        text.tr("‘’‛ʼ", "'").tr("“”„‟", "\"").tr("‐‑‒–—―", "-")
      end
  end
end
