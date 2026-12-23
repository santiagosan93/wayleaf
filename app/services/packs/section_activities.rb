module Packs
  class SectionActivities
    AUDIENCES = %w[ grown_up kids ].freeze
    POINTS = (0..20)

    def initialize(pack, eligible)
      @pack = pack
      @eligible = eligible.index_by(&:key)
      @text = pack.chapter.text
      @plain_text = plain_marks(@text)
    end

    def call(entries)
      Array(entries).filter_map { |entry| clean(entry) }.uniq { |activity| activity["key"] }
    end

    private

      def clean(entry)
        registry = @eligible[entry["key"]]
        return unless registry

        parts = Array(entry["parts"]).filter_map { |part| part_of(part) }
        cue_words = registry.cues ? words_in_text(entry["cue_words"]) : []
        positions = positions_for(registry, entry["picture_positions"])
        return if parts.empty? || (registry.cues && cue_words.empty?) || (registry.pictures && positions.empty?)

        {
          "key" => registry.key, "types" => registry.types, "parts" => parts,
          "picture_positions" => positions, "cue_words" => cue_words, "points" => points_of(entry["points"])
        }
      end

      def part_of(part)
        text = part["text"].to_s.squish
        { "audience" => part["audience"], "text" => text } if AUDIENCES.include?(part["audience"]) && text.present?
      end

      def words_in_text(words)
        Array(words).filter_map { |word| word.to_s.squish.presence }.filter_map { |word| as_written(word) }.uniq
      end

      def as_written(word)
        pattern = plain_marks(word).split.map { |part| Regexp.escape(part) }.join("\\s+")
        found = @plain_text.match(/(?<![[:alnum:]])#{pattern}(?![[:alnum:]])/i)
        @text[found.begin(0), found[0].length] if found
      end

      def plain_marks(text)
        text.tr("‘’‛ʼ", "'").tr("“”„‟", "\"").tr("‐‑‒–—―", "-")
      end

      def positions_for(registry, positions)
        return [] unless registry.pictures

        pictures = @pack.planned_pictures
        pictures = pictures.select { |picture| picture["opening"] } if registry.pictures == :opening
        pictures = pictures.select { |picture| picture["kind"] == "scene" }
        allowed = pictures.map { |picture| picture["position"] }

        Array(positions).map(&:to_i).uniq & allowed
      end

      def points_of(value)
        POINTS.cover?(value.to_i) ? value.to_i : 0
      end
  end
end
