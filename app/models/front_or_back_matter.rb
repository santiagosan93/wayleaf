class FrontOrBackMatter
  SHORTEST_CHAPTER = 500
  NUMBER_WORDS = "one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|(thir|four|fif|six|seven|eigh|nine)teen|(twen|thir|for|fif)ty"
  STORY = /\d|\A(chapter|prologue|epilogue|interlude|[ivxlc]+|#{NUMBER_WORDS})\b/i
  DIVIDER = /\A(part|book|volume)[ ](\d+|[ivxlc]+|#{NUMBER_WORDS})\z/i
  LICENCE = /\A(licen[cs]e|.*project[ ]gutenberg.*)\z/i

  TITLES = /\A(
    (half[ ]?)?title[ ]?page | cover | (table[ ]of[ ])?contents | (list[ ]of[ ])?illustrations |
    imprint | colophon | (un)?copyright([ ](page|notice))? |
    dedication | epigraph | acknowledge?ments? | introduction | preface | foreword | afterword |
    (author|publisher|editor|translator|transcriber)s?[ ]notes? | (a[ ])?note[ ]on[ ]the[ ]text |
    about[ ]the[ ](author|illustrator|publisher|book)s? | (also|(other[ ])?(books|works))[ ]by[ ].* | praise[ ]for[ ].* |
    bibliography | glossary | index | (foot|end)?notes
  )\z/xi

  def self.among(chapters)
    new(chapters).found
  end

  def initialize(chapters)
    @chapters = chapters.to_a
    @typical = @chapters.map { |chapter| length(chapter) }.sort[@chapters.size / 2].to_i
  end

  def found
    likely = @chapters.select { |chapter| titled?(chapter) } | edge(@chapters) | edge(@chapters.reverse)
    safe = @chapters.select.with_index { |chapter, index| likely.include?(chapter) && !holds_a_later_chapter?(index) }
    safe.size == @chapters.size ? [] : safe
  end

  private

    def edge(chapters)
      chapters.take_while { |chapter| titled?(chapter) || tiny?(chapter) }
    end

    def titled?(chapter)
      title = plain(chapter.title)
      return true if LICENCE.match?(title)
      return tiny?(chapter, numbered: true) if DIVIDER.match?(title)

      TITLES.match?(title) && length(chapter) <= @typical / 2
    end

    def tiny?(chapter, numbered: false)
      length(chapter).between?(1, [ SHORTEST_CHAPTER, @typical / 10 ].min) && (numbered || !STORY.match?(plain(chapter.title)))
    end

    def holds_a_later_chapter?(index)
      return false if length(@chapters[index]).zero?

      emptied = @chapters.drop(index + 1).take_while { |chapter| length(chapter).zero? }
      !emptied.all? { |chapter| titled?(chapter) }
    end

    def plain(title)
      title.delete("'’").gsub(/[^[:alnum:]]+/, " ").strip
    end

    def length(chapter)
      chapter.text.strip.length
    end
end
