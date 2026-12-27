module Pdf
  module Heading
    UNITS = "one|two|three|four|five|six|seven|eight|nine".freeze
    NUMBER_WORDS = "(?:twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)(?:[ -](?:#{UNITS}))?|" \
      "ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|#{UNITS}".freeze
    NUMBER = "(?:\\d{1,3}|[ivxlc]+|#{NUMBER_WORDS})".freeze
    CHAPTER = /\Achapter[[:space:]]+#{NUMBER}\b/i
    NAME_AFTER_MARK = "[[:space:]]*[.:—–-][[:space:]]*[[:upper:]\\d“\"'‘].*(?<![.,;])".freeze
    NAME_IN_CAPITALS = "[^[:alnum:]]+[[:upper:]][^[:lower:]]*".freeze
    NAMED = /\A(?i:prologue|epilogue|interlude)(?:\.|#{NAME_AFTER_MARK}|#{NAME_IN_CAPITALS})?\z/
    BARE = /\A(?:chapter[[:space:]]+)?#{NUMBER}\.?\z/i
    DIVIDER = /\A(?:part|book|volume)[[:space:]]+#{NUMBER}\b/i
    DIVIDER_LINE = /#{DIVIDER.source}(?:[[:space:]]*[.:—–-][[:space:]]*\S.*|\.)?\z/i
    NUMBERING = /\A(?:chapter[[:space:]]+#{NUMBER}\b[[:space:]]*[.:)—–-]?|#{NUMBER}[[:space:]]*[.:)—–-]|\d{1,3}[[:space:]])[[:space:]]*/i
    LEADER = /(?:\.[[:space:]]?){2,}[[:space:]]*\d+\z/
    MAX_LENGTH = 90

    def self.line?(text)
      return false if text.length > MAX_LENGTH || LEADER.match?(text)
      return true if NAMED.match?(text)

      match = CHAPTER.match(text)
      return false unless match

      rest = match.post_match
      rest.match?(/\A[[:space:]]*(?:[.:—–-]|\z)/) || !rest.match?(/[[:lower:]]/)
    end

    def self.part?(text)
      text.length <= MAX_LENGTH && DIVIDER_LINE.match?(text) && !LEADER.match?(text)
    end

    def self.any?(text)
      line?(text) || part?(text)
    end

    def self.opening(title)
      key(title[CHAPTER] || title[DIVIDER] || title[/\A[[:alpha:]]+/])
    end

    def self.number(title)
      match = title[NUMBERING]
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
