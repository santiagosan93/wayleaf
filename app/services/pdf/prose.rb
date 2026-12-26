module Pdf
  module Prose
    SOFT_HYPHEN = "\u00AD".freeze
    WORD = /[[:alpha:]]+(?:-[[:alpha:]]+)*/
    HALF_WORD_LENGTH = 3
    LONGEST_WORD = 60

    def self.vocabulary(lines)
      broken = false

      lines.each_with_object(Set.new) do |line, words|
        found = line.text.scan(WORD)
        found.shift if broken
        broken = broken_word?(line.text)
        found.pop if broken
        words.merge(found.map(&:downcase))
      end
    end

    def self.paragraphs(lines, vocabulary)
      lines.slice_before(&:opens_paragraph).map { |paragraph| join(paragraph.map(&:text), vocabulary) }.join("\n\n")
    end

    def self.join(texts, vocabulary)
      joined = texts.each_with_object(+"") { |line, text| append(text, line, vocabulary) }
      joined.delete(SOFT_HYPHEN)
    end

    def self.broken_word?(text)
      text.end_with?(SOFT_HYPHEN) || (text.end_with?("-") && text[-2]&.match?(/[[:alpha:]]/))
    end

    def self.append(text, line, vocabulary)
      if text.empty? || text.end_with?("—") || line.start_with?("—")
        text << line
      elsif broken_word?(text)
        text.chop! if text.end_with?("-") && split_word?(text, line, vocabulary)
        text << line
      else
        text << " " << line
      end
    end

    def self.split_word?(text, line, vocabulary)
      return false unless line.match?(/\A[[:lower:]]/)

      started = text.last(LONGEST_WORD).split(" ").last.chop
      head = started[/[[:alpha:]]+\z/].to_s.downcase
      tail = line[/\A[[:alpha:]]+/].downcase
      return false if started.match?(/[[:alpha:]]-[[:alpha:]]/) || vocabulary.include?("#{head}-#{tail}")

      vocabulary.include?("#{head}#{tail}") || !two_words?(head, tail, vocabulary)
    end

    def self.two_words?(head, tail, vocabulary)
      [ head, tail ].all? { |half| half.length >= HALF_WORD_LENGTH && vocabulary.include?(half) }
    end

    private_class_method :append, :split_word?, :two_words?
  end
end
