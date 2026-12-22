# Reading groups and the chapter screen

A grown-up opens a book from the library, makes named reading groups for it, and sees a group's chapter list with the six activity sections. Only approved books get groups. Removing a book from the library removes its groups, and an uploaded book is deleted for good with its files.

## Sub-features

- `book-page` `GET /grown_up_books/:id` shows the book's reading groups, or "No reading groups yet" with a "Make your first reading group" button. An unapproved book redirects to its chapter check. The library cover links here.
- `new-group` `GET /grown_up_books/:id/reading_groups/new` and `POST` ask for a name, one of four age ranges and a score mode. An invalid group shows the reasons.
- `group-page` `GET /reading_groups/:id` lists the chapters (number, title, first line), a "Start here" hint on chapter 1, a disabled "Make pack" button per chapter (inert, packs are not built yet) and the six section checkboxes.
- `sections-autosave` unticking or ticking a section saves at once through the `auto-submit` Stimulus controller, with no button. Only a real browser shows this.
- `edit-group` `GET /reading_groups/:id/edit` and `PATCH` change name, age range and score mode, which show after a reload.
- `remove-group` "Remove group" on the group page asks for confirmation, then returns to the book page.
- `remove-book` "Remove <title>" on the book page asks for confirmation. A catalog book stays in Wayleaf. An uploaded book, its chapters, groups, cover and source file are deleted, from the tables and from disk.

## How to get to it (user POV)

- Sign in, click a cover in the library, click "Make your first reading group", fill in the name, pick an age range, click "Create reading group", and land on the chapters.

## Driving it

- Copy `gutenberg-16-peter-pan.epub` and `peter-and-wendy.epub` into `tmp/books/` (git-ignored), export `WAYLEAF_FAKE_GOOGLE=true`, `VERIFY_DB` and `VERIFY_PORT`, then run `launch.sh`.
- Run `scripts/reading_groups.sh reading-groups`. It uploads and approves *Peter Pan* as setup, walks book, new group, chapters for "Bedtime with Mia" (4 to 5), adds "Saturdays with Leo" (8 to 10, team), edits Mia to 6 to 7 and team, unticks two sections, reloads, uploads and approves *Peter and Wendy* with a group, removes it and checks its rows, blobs and files are gone, then removes *Peter Pan* and checks the book and its 17 chapters stay. It prints `READING-GROUPS PASS` and saves screenshots, page text and `results.txt` to `tmp/verify-evidence/reading-groups/`.
- Pass if the first visit takes exactly three screens (book, new group, chapters), the age range, score mode and sections persist after a reload, and the removal counts match.

## Gotchas

- The script sets up its own library, so run it against a fresh database.
- The confirmation dialogs are Turbo's `data-turbo-confirm`, so the script wraps the click in `accept_confirm`.
- Disabled "Make pack" buttons are checked by the `disabled` attribute and the label, not by clicking.
