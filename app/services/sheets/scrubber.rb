module Sheets
  class Scrubber
    TITLES = %w[ Mr. Mrs. Miss The ].freeze

    def initialize(book)
      @book = book
    end

    def call(text)
      text.gsub(pattern, swaps)
    end

    private

      def swaps
        @swaps ||= begin
          table = { "of #{@book.title}" => "of a classic children's story", "for #{@book.title}" => "for a classic children's story" }

          @book.subjects.order(:id).group_by(&:kind).each_value do |subjects|
            subjects.each.with_index(1) do |subject, number|
              label = "#{subject.kind} #{number}"
              table[subject.name] ||= label
              first = subject.name.split.first
              table[first] ||= label unless TITLES.include?(first)
            end
          end

          table[@book.title] ||= "a classic children's story"
          table
        end
      end

      def pattern
        @pattern ||= /\b(?:#{swaps.keys.sort_by { |name| -name.length }.map { |name| Regexp.escape(name) }.join('|')})\b/
      end
  end
end
