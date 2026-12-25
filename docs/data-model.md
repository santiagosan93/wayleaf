# Data model

The tables Wayleaf needs for its first version, and the rules they follow. Terms are defined in [GLOSSARY.md](../GLOSSARY.md), and the build order is in [plan.md](plan.md). The tables are added slice by slice, so the "PR" column says which pull request creates each one.

## Tables

| Table | Columns | Added in |
|---|---|---|
| `grown_ups` | `google_uid` (unique), `email`, `name`, `paper_size` (`a4` or `letter`, default `a4`) | PR 1 |
| `books` | `title`, `author`, `gutenberg_id` (unique when present, read from the EPUB's identifier), `uploader_id` (the grown-up who uploaded it), `chapters_approved_at`, `creation_token` (unique per uploader, made from the upload form's token and the file, so the same form sent twice makes one book). Attachments: `cover`, `source_file` | PR 2 |
| `grown_up_books` | `grown_up_id`, `book_id`, unique together | PR 2 |
| `chapters` | `book_id`, `position` (unique per book), `title`, `text`, `analysis` (JSON), `analyzed_at`, `analysis_refused_at` | PR 2, PR 4 |
| `reading_groups` | `grown_up_book_id`, `name`, `age_range`, `score_mode` (`everyone` or `team`), `sections` (list of section keys, all six by default) | PR 3 |
| `subjects` | `book_id`, `kind` (`character`, `place` or `object`), `key` (a slug the analysis gives it, unique per book), `name`, `first_chapter_id` | PR 4 |
| `looks` | `subject_id`, `from_chapter_id`, `design_card` (JSON: `book_description`, `signature_colours`, `signature_detail`, `build`), unique on subject and from chapter | PR 4 |
| `sheets` | `look_id`, `age_range`, `status` (`pending`, `drawn` or `refused`), unique on look and age range. Attachment: `image` | PR 4 |
| `chapter_packs` | `chapter_id`, `age_range`, `scene_plan` (JSON, null until planned: 3 to 5 scenes in story order with `position`, `moment`, `subject_keys`, `names` and `opening`, plus a `coloring` entry for 4 to 5 and 6 to 7), `requested_sections` (every section key any group has clicked Make pack for, in the fixed section order), unique on chapter and age range. `updated_at` is the pack job's heartbeat. `out_of_service_at` is set when the pack stopped because an AI account can't be used (no credits, bad key), and cleared by the next click on Make pack. `out_of_service_reason` is set and cleared with it: `image_out_of_credit`, `writing_out_of_credit` or `out_of_service` (any other account problem). The first reason stays when more jobs fail. It is null on a pack stopped before the column existed. `pictures.retry_outcome` uses the same three values | PR 5 |
| `pictures` | `chapter_pack_id`, `position` (unique per pack), `kind` (`scene` or `coloring`), `plan` (JSON copy of its scene plan entry), `status` (`pending`, `drawn` or `refused`). Attachment: `image`. A row exists once its drawing has started | PR 5 |
| `pack_sections` | `chapter_pack_id`, `key` (one of the six section keys, unique per pack), `activities` (JSON list: activity key, `parts` each marked `grown_up` or `kids`, `picture_positions`, `cue_words`), `status` (`pending`, `written` or `refused`). A row exists once its writing has started | PR 5 |
| `left_out_pictures` | `reading_group_id`, `picture_id`, unique on both. A row means the group leaves that picture out | PR 6 |

```
grown_ups ─< grown_up_books >─ books ─< chapters ─< chapter_packs ─< pictures ─< left_out_pictures >─ reading_groups
                 │                 │                              └─< pack_sections
                 └─< reading_groups │
                                   └─< subjects ─< looks ─< sheets
```

## Rules

- **Shared content and group choices are kept apart.** Everything generated (chapter packs, pictures, sections, sheets) belongs to a chapter or a book and an age range, never to a reading group. A group's own choices live only in `reading_groups.sections` and `left_out_pictures`. See [ADR 0001](adr/0001-shared-chapter-packs.md).
- **Which books are kept.** A book exists while a grown-up book points to it, unless it is in the catalog. A book is in the catalog when `gutenberg_id` is present. When a grown-up book is removed, its reading groups go with it, and the book is removed too if it is not in the catalog and no grown-up book points to it any more.
- **The chapter list locks itself.** It can be changed until any of the book's chapters has a chapter pack. Lock status is worked out from the data, not stored.
- **"Ready" is worked out, not stored.** A pack is ready for a group when its scene plan exists, every planned picture is finished (drawn or refused) and every section the group chose is finished (written or refused). It is making while a needed part is unfinished and the pack job has touched the pack in the last five minutes, and otherwise the chapter shows "Make pack", which makes only what is missing. If any chapter up to this one had its analysis refused, the chapter can't be made. There is no pack status column to keep in sync.
- **The activity table is code.** `Activity::ALL` holds every row of the product's activity table except "Across the book": key, label, section, types, the age ranges it suits, whether it needs cue words from the text and whether it needs an earlier chapter. A section's writer is given only its section's activities that suit the age range, and the reply is checked against that list.
- **Score mode generates nothing.** The scoring paragraph in the reading guide is fixed wording filled with the chapter's points and target, chosen when the PDF is built.
- **Looks follow the spoiler rule.** A character or place whose appearance changes gets a second look from the chapter where it changes. Sheets belong to a look, so a later look never appears in an earlier chapter.
- **A chapter's sheets are for the subjects present in it.** The analysis lists `subjects_present`, the keys of every character, place and object that appears on the page, old or new. A pack for a chapter draws a sheet only for those, plus anything the chapter introduces or changes, so a character who never comes back costs nothing after their last chapter. A chapter analysed before this list existed falls back to its new and changed subjects.
- **Chapters are analysed in order.** Analysing chapter 5 first analyses chapters 1 to 4 if they haven't been, so Wayleaf knows which characters and places already exist. If Claude refuses a chapter, `analysis_refused_at` is set and that is final: Claude is never asked about it again, and the chapters after it are not analysed either, because they need it for context. Asking for sheets of a chapter at or after a refused one makes no calls and returns `:analysis_refused`.
- **Generation only makes what is missing.** Each generation job reads what exists and makes only the difference, so running it twice, or after a crash, ends in the same state.
- **Fixed lists live in code.** The four age ranges with their art styles, the six activity sections and the activity table are constants in code, not tables.
- **Files live in Active Storage.** Covers, uploaded book files, sheet images and picture images are Active Storage attachments, never stored in a database column. Text and JSON stay in Postgres.
- **The PDF is not stored.** It is built from stored parts on each download, so a group's choices can change at no cost.
