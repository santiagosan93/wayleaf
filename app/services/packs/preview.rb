module Packs
  class Preview
    Card = Data.define(:picture, :left_out, :dependents) do
      def coloring?
        picture.kind == "coloring"
      end

      def label
        coloring? ? "Coloring page" : "Picture #{picture.position}"
      end

      def description
        picture.plan["names"].to_a.to_sentence
      end
    end

    def initialize(reading_group, pack)
      @reading_group = reading_group
      @pack = pack
      @left_out = reading_group.left_out_picture_ids
      @content = Content.new(reading_group, pack, left_out: @left_out)
    end

    attr_reader :content

    def cards
      @content.pictures.map { |picture| build(picture) }
    end

    def card(picture_id)
      cards.find { |card| card.picture.id == picture_id }
    end

    def needing_some_picture
      @content.needing_some_picture
    end

    def chosen_sections
      ActivitySection::ALL.select { |section| @reading_group.sections.include?(section.key) }
    end

    def sections_left_empty
      stored = @pack.pack_sections.index_by(&:key)

      chosen_sections.select { |section| stored[section.key] && stored[section.key].activities.empty? }
    end

    private

      def build(picture)
        Card.new(picture: picture, left_out: @left_out.include?(picture.id), dependents: @content.dependents(picture))
      end
  end
end
