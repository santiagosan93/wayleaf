class FrontOrBackMatter
  LONGEST_TITLE_PAGE = 500
  NUMBER_WORDS = "one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|(thir|four|fif|six|seven|eigh|nine)teen|(twen|thir|for|fif)ty"
  STORY = /\d|\A(chapter|prologue|epilogue|interlude|[ivxlc]+|#{NUMBER_WORDS})\b/i
  DIVIDER = /\A(part|book|volume)[ ](\d+|[ivxlc]+|#{NUMBER_WORDS})\z/i
  LICENCE = /\A(.*project[ ]gutenberg[ ](tm[ ])?)?licen[cs]e\z/i

  TITLES = /\A(
    (half[ ]?)?title[ ]?page | cover | (table[ ]of[ ])?contents | (list[ ]of[ ])?illustrations |
    imprint | colophon | (un)?copyright([ ](page|notice))? |
    dedication | epigraph | acknowledge?ments? | introduction | preface | foreword | afterword |
    (author|publisher|editor|translator|transcriber)s?[ ]notes? | (a[ ])?note[ ]on[ ]the[ ]text |
    about[ ]the[ ](author|illustrator|publisher|book)s? | (also|(other[ ])?(books|works))[ ]by[ ].* | praise[ ]for[ ].* |
    bibliography | glossary | index | (foot|end)?notes | .*project[ ]gutenberg.* | #{Regexp.escape(Books::OPENING_TITLE)}
  )\z/xi

  def self.among(chapters, author:)
    new(chapters, author).found
  end

  def self.aside?(title)
    words = plain(title)
    LICENCE.match?(words) || TITLES.match?(words)
  end

  def self.plain(title)
    title.delete("'’").gsub(/[^[:alnum:]]+/, " ").strip
  end

  def initialize(chapters, author)
    @chapters = chapters.to_a
    @author = author
    @typical = @chapters.map { |chapter| length(chapter) }.sort[@chapters.size / 2].to_i
  end

  def found
    likely = @chapters.select { |chapter| titled?(chapter) } | edge(@chapters) | edge(@chapters.reverse)
    safe = @chapters.select.with_index { |chapter, index| likely.include?(chapter) && !holds_a_later_chapter?(index) }
    safe.size == @chapters.size ? [] : safe
  end

  private

    def edge(chapters)
      chapters.take_while { |chapter| titled?(chapter) || title_page?(chapter) }
    end

    def titled?(chapter)
      title = self.class.plain(chapter.title)
      return true if LICENCE.match?(title)
      return only_a_title?(chapter) if DIVIDER.match?(title)

      TITLES.match?(title) && length(chapter) <= @typical / 2
    end

    def title_page?(chapter)
      return false if STORY.match?(self.class.plain(chapter.title))

      only_a_title?(chapter) || names_the_author?(chapter)
    end

    def only_a_title?(chapter)
      chapter.text.squish.casecmp?(chapter.title.squish)
    end

    def names_the_author?(chapter)
      return false if @author.blank? || length(chapter) > [ LONGEST_TITLE_PAGE, @typical / 10 ].min

      heading = Regexp.escape("#{chapter.title} by #{@author}".squish)
      chapter.text.squish.match?(/\A#{heading}(?!\w)/i)
    end

    def holds_a_later_chapter?(index)
      return false if length(@chapters[index]).zero?

      emptied = @chapters.drop(index + 1).take_while { |chapter| length(chapter).zero? }
      !emptied.all? { |chapter| titled?(chapter) }
    end

    def length(chapter)
      chapter.text.strip.length
    end
end
