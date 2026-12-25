class FrontOrBackMatter
  SHORTEST_CHAPTER = 500
  NUMBERED = /\A(chapter|\d+|[ivxlc]+)\b/i

  TITLES = /\A(
    (half[ ]?)?title[ ]?page | cover | (table[ ]of[ ])?contents | (list[ ]of[ ])?illustrations |
    imprint | colophon | (un)?copyright([ ](page|notice))? | licen[cs]e | .*project[ ]gutenberg.* |
    dedication | epigraph | acknowledge?ments? | introduction | preface | foreword | afterword |
    (author|publisher|editor|translator|transcriber)s?[ ]notes? | (a[ ])?note[ ]on[ ]the[ ]text |
    about[ ]the[ ](author|illustrator|publisher|book)s? | (also|(other[ ])?(books|works))[ ]by[ ].* | praise[ ]for[ ].* |
    bibliography | glossary | index | (foot|end)?notes
  )\z/xi

  def self.among(chapters)
    found = chapters.select { |chapter| new(chapter).found? }
    found.size == chapters.size ? [] : found
  end

  def initialize(chapter)
    @title = chapter.title.delete("'’").gsub(/[^[:alnum:]]+/, " ").strip
    @length = chapter.text.squish.length
  end

  def found?
    TITLES.match?(@title) || (@length < SHORTEST_CHAPTER && !NUMBERED.match?(@title))
  end
end
