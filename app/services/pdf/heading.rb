module Pdf
  module Heading
    UNITS = %w[ one two three four five six seven eight nine ].freeze
    TEENS = %w[ ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen ].freeze
    TENS = %w[ twenty thirty forty fifty sixty seventy eighty ninety ].freeze
    NUMBER_WORDS = "(?:#{TENS.join("|")})(?:[ -](?:#{UNITS.join("|")}))?|#{[ *TEENS, *UNITS ].join("|")}".freeze
    NUMBER = "(?:\\d{1,3}|[ivxlc]+|#{NUMBER_WORDS})".freeze
    CHAPTER = /\Achapter[[:space:]]+#{NUMBER}\b/i
    NAME_AFTER_MARK = "[[:space:]]*[.:—–-][[:space:]]*[[:upper:]\\d“\"'‘].*(?<![.,;])".freeze
    NAME_IN_CAPITALS = "[^[:alnum:]]+[[:upper:]][^[:lower:]]*".freeze
    NAMED = /\A(?i:prologue|epilogue|interlude)(?:\.|#{NAME_AFTER_MARK}|#{NAME_IN_CAPITALS})?\z/
    BARE = /\A(?:chapter[[:space:]]+)?#{NUMBER}\.?\z/i
    DIVIDER = /\A(?:part|book|volume)[[:space:]]+#{NUMBER}\b/i
    DIVIDER_LINE = /#{DIVIDER.source}(?:[[:space:]]*[.:—–-][[:space:]]*\S.*|\.)?\z/i
    NUMBERING = /\A(?:chapter[[:space:]]+#{NUMBER}\b[[:space:]]*[.:)—–-]?|#{NUMBER}[[:space:]]*[.:)—–-]|\d{1,3}[[:space:]])[[:space:]]*/i
    NAME_AFTER_SPACE = /\A,?[[:space:]]+[^[:lower:][:space:]]/
    NAME_AFTER_NUMBER = /\A(?!(?i:chapter)\b|[[:upper:]]\.)[^[:lower:]]/
    LARGER_THAN_TEXT = 1.15
    LEADER = /\.[[:space:]]?\.[[:space:]]*\d+\z/
    MAX_LENGTH = 90

    def self.line?(text, large: false)
      return false if text.length > MAX_LENGTH || LEADER.match?(text)
      return true if NAMED.match?(text)

      match = CHAPTER.match(text)
      return false unless match

      rest = match.post_match
      rest.match?(/\A[[:space:]]*(?:[.:—–-]|\z)/) || !rest.match?(/[[:lower:]]/) || (large && NAME_AFTER_SPACE.match?(rest))
    end

    def self.part?(text)
      text.length <= MAX_LENGTH && DIVIDER_LINE.match?(text) && !LEADER.match?(text)
    end

    def self.any?(text, large: false)
      line?(text, large: large) || part?(text)
    end

    def self.number_line?(text, large:)
      return false if !large || text.length > MAX_LENGTH || LEADER.match?(text) || CHAPTER.match?(text)

      BARE.match?(text) || NUMBERING.match(text)&.post_match&.match?(NAME_AFTER_NUMBER) || false
    end

    def self.opening(title)
      key(title[CHAPTER] || title[DIVIDER] || title[/\A[[:alpha:]]+/])
    end

    def self.number(title)
      match = title[BARE] || title[NUMBERING]
      key(match) if match
    end

    def self.bare?(text)
      text.length <= MAX_LENGTH && BARE.match?(text)
    end

    def self.numbered?(title)
      NUMBERING.match?(title)
    end

    def self.keys(title)
      full = key(title)
      parts = [ title.sub(NUMBERING, ""), title[CHAPTER] ].compact.map { |part| key(part) }
      [ full, *parts.select { |part| part.length >= 4 } ].reject(&:empty?).uniq
    end

    def self.key(text)
      text.unicode_normalize(:nfkc).downcase.gsub(/[^[:alnum:]]/, "")
    end
  end
end
