module Packs
  module SceneSchema
    def self.build(keys, coloring:)
      subject_keys = { type: "array", items: { type: "string", enum: keys } }

      scene = {
        type: "object",
        additionalProperties: false,
        required: %w[ moment subject_keys opening ],
        properties: {
          moment: { type: "string", description: "one or two plain sentences saying what the picture shows: who is doing what, where. No names of things that are not in this chapter." },
          subject_keys: subject_keys.merge(description: "keys of the characters, places and objects this picture shows, from the list given"),
          opening: { type: "boolean", description: "true only for a scene from the very beginning of the chapter that can be shown before reading without giving away anything later in the chapter" }
        }
      }

      properties = { scenes: { type: "array", items: scene, description: "3 to 5 scenes, in the order they happen in the chapter" } }

      if coloring
        properties[:coloring] = {
          type: "object",
          additionalProperties: false,
          required: %w[ moment subject_keys ],
          properties: {
            moment: { type: "string", description: "one simple moment with one to three characters, easy to colour in" },
            subject_keys: subject_keys.merge(description: "keys of the characters it shows")
          }
        }
      end

      { type: "object", additionalProperties: false, required: properties.keys.map(&:to_s), properties: properties }
    end
  end
end
