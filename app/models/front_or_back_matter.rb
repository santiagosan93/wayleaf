class FrontOrBackMatter
  SHORTEST_CHAPTER = 500
  STORY = /\A(chapter|prologue|epilogue|interlude|\d+|[ivxlc]+|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|(thir|four|fif|six|seven|eigh|nine)teen|(twen|thir|for|fif)ty)\b/i

  TITLES = /\A(
    (half[ ]?)?title[ ]?page | cover | (table[ ]of[ ])?contents | (list[ ]of[ ])?illustrations |
    imprint | colophon | (un)?copyright([ ](page|notice))? | licen[cs]e | .*project[ ]gutenberg.* |
    dedication | epigraph | acknowledge?ments? | introduction | preface | foreword | afterword |
    (author|publisher|editor|translator|transcriber)s?[ ]notes? | (a[ ])?note[ ]on[ ]the[ ]text |
    about[ ]the[ ](author|illustrator|publisher|book)s? | (also|(other[ ])?(books|works))[ ]by[ ].* | praise[ ]for[ ].* |
    bibliography | glossary | index | (foot|end)?notes
  )\z/xi

  def self.among(chapters)
    typical = chapters.map { |chapter| chapter.text.length }.sort[chapters.size / 2].to_i
    limit = [ SHORTEST_CHAPTER, typical / 10 ].min

    found = chapters.each_cons(2).filter_map { |chapter, following| chapter if new(chapter, limit).found? && !new(following, limit).left_empty? }
    found << chapters.last if chapters.any? && new(chapters.last, limit).found?
    found.size == chapters.size ? [] : found
  end

  def initialize(chapter, limit)
    @title = chapter.title.delete("'’").gsub(/[^[:alnum:]]+/, " ").strip
    @text = chapter.text.squish
    @limit = limit
  end

  def found?
    titled? || (@text.present? && @text.length < @limit && !STORY.match?(@title))
  end

  def left_empty?
    @text.empty? && !titled?
  end

  private

    def titled?
      TITLES.match?(@title)
    end
end
