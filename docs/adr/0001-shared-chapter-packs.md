# Chapter packs belong to a chapter and an age range, not to a reading group

Generated content (pictures, activity sections, reading guide text, reference sheets) is stored once per chapter and age range, and reading groups only store their own choices on top of it: which sections they want and which pictures they leave out. Making a pack costs real money in AI calls, and two groups of the same age range on the same chapter, or two families with the same Gutenberg book, would otherwise pay for identical work. So `chapter_packs` has no `reading_group_id` on purpose, and the PDF is assembled per group at download time.

## Considered Options

- **A pack per reading group.** Simpler to reason about, and each group could have its own redraws. Rejected because every new group would regenerate content that already exists, and the catalog could never share packs between families.
- **Normalised tables for every generated item** (scenes, activities, guide blocks). Rejected because activities are only ever rendered, never searched. One JSON `content` per section does the same job with fewer tables.

## Consequences

- A picture can't be redrawn for one family alone, because it is shared. Disliked pictures can only be left out, and only missing pictures get "try again".
- Uploads that aren't Gutenberg books are never matched across accounts, so their packs stay private even though the mechanism would allow sharing.
