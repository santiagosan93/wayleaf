module Packs
  module SectionSchema
    def self.build(activity_keys)
      part = {
        type: "object",
        additionalProperties: false,
        required: %w[ audience text ],
        properties: {
          audience: { type: "string", enum: %w[ grown_up kids ], description: "grown_up: words to say or things to do for the grown-up. kids: the few words that go on the kids' own page" },
          text: { type: "string" }
        }
      }

      activity = {
        type: "object",
        additionalProperties: false,
        required: %w[ key parts picture_positions cue_words points ],
        properties: {
          key: { type: "string", enum: activity_keys },
          parts: { type: "array", items: part },
          picture_positions: { type: "array", items: { type: "integer" }, description: "positions of the pictures this activity uses; empty if it uses none" },
          cue_words: { type: "array", items: { type: "string" }, description: "words from the chapter's text, exactly as written there, that kids listen for or count; empty if the activity has none" },
          points: { type: "integer", description: "points one success is worth: 5 for a simple cue, 10 for a bingo line, 0 when the activity is not scored" }
        }
      }

      {
        type: "object",
        additionalProperties: false,
        required: %w[ activities ],
        properties: { activities: { type: "array", items: activity, description: "one entry for each activity in the list, in the same order" } }
      }
    end
  end
end
