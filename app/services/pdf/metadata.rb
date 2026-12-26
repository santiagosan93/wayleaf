module Pdf
  class Metadata
    JUNK_TITLE = /\A(?:untitled.*|(?:document|doc|draft|book|layout|scan|new|slide|print|output|temp)[ _-]?\d*|microsoft (?:word|powerpoint|excel)\b.*|.*\.(?:docx?|pdf|indd|pages|odt|rtf|tex|qxd|dvi|ps|pub|fm|txt|html?|epub))\z/i
    JUNK_AUTHOR = /\A(?:admin(?:istrator)?|(?:windows )?user|owner|unknown|author|default|anonymous|microsoft.*|hp|dell|pc)\z/i
    PATH_LIKE = %r{\A\S*[_\\/]\S*\z}
    NAMED_AUTHOR = /\A(?<title>.+?) by (?<author>(?:[[:upper:]][[:alpha:].'’-]*[ ])+[[:upper:]][[:alpha:]'’-]+)\z/
    NO_TITLE = "PDF book".freeze

    def initialize(document, filename)
      @document = document
      @named = File.basename(filename.to_s.scrub, ".*").sub(/[[:space:]]*\(\d+\)\z/, "")
    end

    def title
      sensible(@document.title, JUNK_TITLE) || sensible(file_title, JUNK_TITLE) || NO_TITLE
    end

    def author
      sensible_author(@document.author) || sensible_author(spaced_name[NAMED_AUTHOR, :author])
    end

    private

      def spaced_name
        spaced = @named.tr("_", " ")
        spaced = spaced.tr("-", " ") unless spaced.include?(" ")
        spaced.squish
      end

      def file_title
        name = spaced_name[NAMED_AUTHOR, :title] || spaced_name
        name == name.downcase ? name.split.map { |word| word.sub(/\A[[:lower:]]/, &:upcase) }.join(" ") : name
      end

      def sensible_author(value)
        text = sensible(value, JUNK_AUTHOR)
        text unless text&.include?("@")
      end

      def sensible(value, junk)
        text = value.to_s.squish
        text if text.match?(/[[:alpha:]]/) && !junk.match?(text) && !PATH_LIKE.match?(text)
      end
  end
end
