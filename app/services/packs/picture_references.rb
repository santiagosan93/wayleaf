module Packs
  class PictureReferences
    WORD_NUMBERS = { "one" => 1, "two" => 2, "three" => 3, "four" => 4, "five" => 5, "six" => 6 }.freeze
    ORDINALS = { "first" => 1, "second" => 2, "third" => 3, "fourth" => 4, "fifth" => 5 }.freeze
    JOIN = /\s*(?:,\s*(?:and\s+|or\s+)?|and\b|or\b|&|to\b|-|–)\s*/i
    NUMBERED = /\b(?:pictures?|cards?)\s+(?:number\s+)?(\d+(?:#{JOIN.source}\d+)*)/i
    SPELLED = /\b(?:picture|card)\s+(?:number\s+)?(one|two|three|four|five|six)\b(?!\s+at\b)/i
    ORDINAL = /\b(first|second|third|fourth|fifth|last)\s+(?:scene\s+)?(?:picture|card)\b/i
    RANGE = /(\d+)\s*(?:to|-|–)\s*(\d+)/i
    UNNUMBERED = /\b(?:scene\s+(?:cards?|pictures?)|picture\s+pages?|(?:the|these|those|each|this)\s+(?:[a-z]+\s+)?pictures?|(?:show|hold\s+up)(?:\s+(?:the|them|her|him|a|some))?\s+pictures?)\b/i
    COLORING = /\bcolou?ring\s+(?:page|picture|sheet)\b/i

    def initialize(scene_numbers:, coloring_number:)
      @scene_numbers = scene_numbers
      @coloring_number = coloring_number
    end

    def numbers(activity)
      text = text_of(activity)
      named = activity.fetch("picture_positions") + digits(text) + spelled(text) + ordinals(text)
      named += [ @coloring_number || 0 ] if text.match?(COLORING)
      named.uniq
    end

    def missing?(activity, available)
      named = numbers(activity)
      return (named - available).any? if named.any?

      text_of(activity).match?(UNNUMBERED) && (available & @scene_numbers).empty?
    end

    private

      def text_of(activity)
        activity.fetch("parts").pluck("text").join("\n")
      end

      def digits(text)
        text.scan(NUMBERED).flatten.flat_map do |list|
          ranged = list.scan(RANGE).flat_map { |from, to| (from.to_i..to.to_i).first(10) }
          ranged + list.scan(/\d+/).map(&:to_i)
        end
      end

      def spelled(text)
        text.scan(SPELLED).flatten.map { |word| WORD_NUMBERS.fetch(word.downcase) }
      end

      def ordinals(text)
        text.scan(ORDINAL).flatten.filter_map do |word|
          word.casecmp?("last") ? @scene_numbers.max : ORDINALS.fetch(word.downcase)
        end
      end
  end
end
