# Reading groups and the chapter screen

A grown-up opens a book from the library, makes named reading groups for it, and sees a group's chapter list with the six activity sections. Only approved books get groups. Removing a book from the library removes its groups, and an uploaded book is deleted for good with its files.

## Sub-features

- `book-page` `GET /grown_up_books/:id` shows the book's reading groups, or "No reading groups yet" with a "Make your first reading group" button. An unapproved book redirects to its chapter check. The library cover links here.
- `new-group` `GET /grown_up_books/:id/reading_groups/new` and `POST` ask for a name, one of four age ranges and a score mode. An invalid group shows the reasons.
- `group-page` `GET /reading_groups/:id` lists the chapters (number, title, first line), a "Start here" hint on chapter 1, a disabled "Make pack" button per chapter (inert, packs are not built yet) and the six section checkboxes.
- `sections-autosave` unticking or ticking a section saves at once through its own form and the `auto-submit` Stimulus controller, with no button: `PATCH /reading_groups/:id/sections/:key` with `on=true` or `on=false`. A form never has two requests in flight, and a tick answers 204 so nothing re-renders. Only a real browser shows this.
- `no-sideways-scroll` no page is wider than the window at 375, 768, 1024 and 1280 px, including a 60-character name with no spaces, whose Edit and Remove buttons stay on screen.
- `tick-keeps-scroll` ticking a section re-renders nothing (204), so the scroll position stays at every width. The group page keeps its morph metas for the rest of its saves.
- `edit-group` `GET /reading_groups/:id/edit` and `PATCH` change name, age range and score mode, which show after a reload.
- `remove-group` "Remove group" on the group page asks for confirmation, then returns to the book page.
- `remove-book` "Remove <title>" on the book page asks for confirmation. A catalog book stays in Wayleaf. An uploaded book, its chapters, groups, cover and source file are deleted, from the tables and from disk.

## How to get to it (user POV)

- Sign in, click a cover in the library, click "Make your first reading group", fill in the name, pick an age range, click "Create reading group", and land on the chapters.

## Driving it

- Copy `gutenberg-16-peter-pan.epub` and `peter-and-wendy.epub` into `tmp/books/` (git-ignored), export `WAYLEAF_FAKE_GOOGLE=true`, `VERIFY_DB` and `VERIFY_PORT`, then run `launch.sh`.
- Run `scripts/reading_groups.sh reading-groups`. It uploads and approves *Peter Pan* as setup, walks book, new group, chapters for "Bedtime with Mia" (4 to 5), adds "Saturdays with Leo" (8 to 10, team), edits Mia to 6 to 7 and team, unticks two sections, reloads, uploads and approves *Peter and Wendy* with a group, removes it and checks its rows, blobs and files are gone, then removes *Peter Pan* and checks the book and its 17 chapters stay. It prints `READING-GROUPS PASS` and saves screenshots, page text and `results.txt` to `tmp/verify-evidence/reading-groups/`.
- Pass if the first visit takes exactly three screens (book, new group, chapters), the age range, score mode and sections persist after a reload, and the removal counts match.

- Run `scripts/reading_group_layout.sh <label>` against the same instance (set `BOOKS_DIR`). It sets up Peter Pan with "Bedtime with Mia" and a 60-letter group, measures `scrollWidth` against `clientWidth` for the library, add-book, book, new group, group, long-name group and edit pages at 375, 768, 1024 and 1280 px, ticks "Play" at 375, 500, 768, 900, 1024 and 1280 px and compares `scrollY` before and after, then ticks two sections 0 to 150 ms apart and checks the database and the boxes agree. It prints `LAYOUT PASS` and saves screenshots and `<label>-results.txt` to `tmp/verify-evidence/reading-group-layout/` (`EVIDENCE_SUBDIR` changes the folder).
- Pass if every page fits, every tick keeps `scrollY` within 2 px, and the quick ticks agree.

- Run `scripts/section_autosave.sh` after `reading_group_layout.sh` has set up Mia, against the same instance. It ticks sections 0 to 30 ms apart, the same box two and three times, all six boxes once and twice, then compares the screen and the database with the state the clicks should leave, and checks `scrollY`. It prints `AUTOSAVE PASS` and saves `results.txt` and screenshots to `tmp/verify-evidence/pr3-autosave-race/` (`EVIDENCE_SUBDIR` changes the folder). Pass if every scenario's screen, database and expected state match.

## Gotchas

- Widths below 500 px come from Chrome device emulation, because a headless window cannot be narrower than 500 px.
- Rebuild Tailwind (`bin/rails tailwindcss:build`) after adding classes to a running instance, or the new classes do nothing.

- The script sets up its own library, so run it against a fresh database.
- The confirmation dialogs are Turbo's `data-turbo-confirm`, so the script wraps the click in `accept_confirm`.
- Disabled "Make pack" buttons are checked by the `disabled` attribute and the label, not by clicking.
