module Analysis
  module Schema
    DESIGN_CARD = {
      type: "object",
      additionalProperties: false,
      required: %w[ book_description signature_colours signature_detail build ],
      properties: {
        book_description: { type: "string", description: "what the book itself says about its looks; empty if nothing" },
        signature_colours: { type: "string", description: "the 1-3 colours that identify it in every picture" },
        signature_detail: { type: "string", description: "for a character one prop that identifies them; for a place or object the 2-4 fixed features that make it recognisable" },
        build: { type: "string", description: "size and body shape for a character; overall shape and size for a place or object" }
      }
    }.freeze

    CHAPTER = {
      type: "object",
      additionalProperties: false,
      required: %w[ summary subjects_present new_subjects look_changes ],
      properties: {
        summary: { type: "string", description: "two or three sentences on what happens in this chapter" },
        subjects_present: {
          type: "array",
          items: { type: "string" },
          description: "keys of every subject that appears on the page in this chapter, known or new, including those in new_subjects and look_changes"
        },
        new_subjects: {
          type: "array",
          items: {
            type: "object",
            additionalProperties: false,
            required: %w[ key kind name design_card ],
            properties: {
              key: { type: "string", description: "lowercase slug, e.g. captain_hook" },
              kind: { type: "string", enum: Subject.kinds.keys },
              name: { type: "string" },
              design_card: DESIGN_CARD
            }
          }
        },
        look_changes: {
          type: "array",
          items: {
            type: "object",
            additionalProperties: false,
            required: %w[ key design_card ],
            properties: {
              key: { type: "string", description: "key of an already known subject whose appearance changes in this chapter" },
              design_card: DESIGN_CARD
            }
          }
        }
      }
    }.freeze
  end
end
