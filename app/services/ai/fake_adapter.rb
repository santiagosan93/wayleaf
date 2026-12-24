module Ai
  class FakeAdapter
    PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/q842iQAAAABJRU5ErkJggg==").freeze

    def text(model:, prompt:, schema:)
      pause
      properties = schema[:properties]
      content = if properties.key?(:new_subjects) then analysis(prompt)
      elsif properties.key?(:scenes) then scenes(properties)
      else activities(properties)
      end

      Reply.new(content: content, usage: { input_tokens: 0, output_tokens: 0 })
    end

    def image(model:, prompt:, references: [])
      pause
      Reply.new(content: PNG, usage: { images: 1 }, content_type: "image/png")
    end

    private

      def pause
        sleep ENV.fetch("WAYLEAF_FAKE_AI_SECONDS", 1).to_f
      end

      def analysis(prompt)
        number = prompt[/=== CHAPTER (\d+)/, 1]
        card = { "book_description" => "", "signature_colours" => "green", "signature_detail" => "a hat", "build" => "small" }
        subject = { "key" => "hero_#{number}", "kind" => "character", "name" => "Hero #{number}", "design_card" => card }
        { "summary" => "Chapter #{number} happens.", "new_subjects" => [ subject ], "look_changes" => [], "subjects_present" => [ subject["key"] ] }
      end

      def scenes(properties)
        keys = properties.dig(:scenes, :items, :properties, :subject_keys, :items, :enum)
        plan = { "scenes" => Array.new(3) { |index| { "moment" => "Moment #{index + 1}.", "subject_keys" => keys.first(1), "opening" => index.zero? } } }
        plan["coloring"] = { "moment" => "A hero to colour.", "subject_keys" => keys.first(1) } if properties.key?(:coloring)
        plan
      end

      def activities(properties)
        keys = properties.dig(:activities, :items, :properties, :key, :enum)
        { "activities" => keys.map { |key| { "key" => key, "parts" => [ { "audience" => "grown_up", "text" => "Try #{key.humanize.downcase}." } ], "picture_positions" => [ 1 ], "cue_words" => [ "the" ], "points" => 5 } } }
      end
  end
end
