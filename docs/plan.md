# Build plan

This plan builds the first version of Wayleaf, as defined in [product.md](product.md) and [GLOSSARY.md](../GLOSSARY.md), in vertical slices. Each pull request (PR) is one slice that a grown-up can use, from the screen down to the tables it needs. No AI is called until PR 4.

Every PR follows the same rules:

- **Branches:** one branch and one PR per slice, opened from a git worktree off `main`. Agents commit and push to the PR branch. The grown-up who owns the repo reviews the PR and merges it.
- **Verification:** tests alone are not enough. A PR is verified only when its unit, live and perf boxes are all checked. The live box drives the real app through the `verify-wayleaf` skill, with a concrete scenario and a condition that decides pass or fail.
- **Independent check:** before merge, an agent that did not write the code runs the live scenario and reports PASS or FAIL.
- **Review gate:** every PR below changes what a grown-up sees, so every PR waits for the owner's review before merge.
- **Code style:** no code comments.

## Landing order

| Step | What it builds | Depends on |
|---|---|---|
| Prototype A | Decide the app's look | none |
| PR 1 | Sign in with Google, app layout, empty library | Prototype A |
| PR 2 | Add a Gutenberg book, check its chapter list | PR 1 |
| PR 3 | Reading groups and the chapter screen | PR 2 |
| PR 4 | AI client, chapter analysis, reference sheets | PR 2 |
| PR 5 | Make a pack | PR 3, PR 4 |
| Prototype B | Decide how PDFs are made | none |
| PR 6 | Pack preview and PDF download | PR 5, Prototype B |
| PR 7 | Upload EPUB and PDF books, generated covers | PR 4 |

```
Prototype A ─▶ PR 1 ─▶ PR 2 ─┬─▶ PR 3 ─┐
                             │         ├─▶ PR 5 ─▶ PR 6
                             └─▶ PR 4 ─┤            ▲
                                       └─▶ PR 7     │
Prototype B ────────────────────────────────────────┘
```

PR 3 and PR 4 are independent once PR 2 lands: one is screens and the other is background jobs, and they touch different files. PR 7 only needs PR 4. The two prototypes depend on nothing and can run at any time before the PRs they gate.

## Prototype A: the app's look

Throwaway pages in `tmp/prototypes/look/`, never in `app/`. They exist only to decide the look.

- [x] Depends on: nothing.
- [x] Decides: the app's look, which must be clean, professional, for grown-ups, laptop first, with any childlike touches subtle.
- [x] Builds: two or three variants of the library grid and the chapter list behind one switcher, in plain HTML with Tailwind from a CDN.
- [x] Result you see: the variants side by side in a browser, with screenshots of each.
- [x] Verification: the owner picked **Grove** on 2026-12-21. PR 1 builds from these choices:
  - **Type:** Literata (600) for headings and the logo, Inter (400, 500, 600) for everything else, both from Google Fonts. Body 15px.
  - **Colours:** background `#F3F5F1`, surfaces `#FFFFFF`, text `#1F2A24`, muted text `#5F6B63`, lines `#DDE4DC`, accent `#2F6B4F` with white text on it, soft accent `#E4EFE7` for pills and the avatar.
  - **Shape:** 14px corners on panels and buttons, 8px on book covers, pill-shaped tags.
  - **Book covers:** every cover gets the same shadow, `0 1px 2px rgba(31,42,36,.10), 0 4px 8px -2px rgba(31,42,36,.12), 0 14px 28px -10px rgba(31,42,36,.38)`, plus a 1px inner edge at `rgba(31,42,36,.10)`, so dark and light covers stand out equally. Covers without an image use the Wayleaf placeholder: soft accent background with the title in Literata.
  - **Childlike touches, kept subtle:** a small line-drawn leaf beside "Wayleaf" in the header, and a ★ instead of a ✓ next to "Ready".
  - **Layout:** header with the logo, "Library", "Settings" and the avatar. Content at most 1080px wide. Library as a five-column grid of covers. A group's page with the chapter list (number, title, first line, then "Ready", a spinner with "Making your pack…", or "Make pack") and a side panel with the six section checkboxes.

## PR 1: sign in and the empty library

Landed on 2026-12-21 as GitHub PR #5, together with the switch to RSpec, HAML views and the custom lint rules.

- [x] Depends on: Prototype A.
- [x] Files: `Gemfile`, `config/`, `db/migrate/`, `app/models/grown_up.rb`, `app/controllers/`, `app/views/layouts/`, `app/views/sessions/`, `app/views/library/`, `spec/`.
- [x] Change: Active Storage installed. A `grown_ups` table (`google_uid`, `email`, `name`, `paper_size`). Sign in and sign out with Google through OmniAuth. The app layout in the chosen look. An empty library page that says how to add a first book.
- [x] Result you see: a signed-out visitor sees a "Sign in with Google" page. After signing in, they land on an empty library with their name in the header.
- [x] Unit: a system spec signs in through OmniAuth's test mode and sees the empty library. Signing out returns to the sign-in page.
- [x] Live: launch with `verify-wayleaf`, sign in through the OmniAuth test mode the verify instance enables, and screenshot the empty library. Pass if the library page shows the grown-up's name and a signed-out request to `/` redirects to sign-in.
- [x] Perf: n/a, no heavy work.
- [x] Owner action needed: a Google OAuth client ID and secret, stored in `.env` by the owner as `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`. Live verification uses test mode, so it does not need them.

## PR 2: add a Gutenberg book and check its chapter list

- [ ] Depends on: PR 1.
- [ ] Files: `db/migrate/`, `app/models/` (`book`, `chapter`, `grown_up_book`), `app/services/gutenberg/`, `app/controllers/`, `app/views/books/`, `app/views/library/`, `spec/`.
- [ ] Change: `books`, `chapters` and `grown_up_books` tables. A Gutenberg search with a shortlist of well-loved classics shown before typing. Importing a book downloads its text and cover, and cuts it into chapters by headings, reusing the trial script's approach. Catalog books are imported once and shared. The first grown-up to add a book sees its chapter list (number, title, first line), deletes entries that aren't chapters, and approves it. Later grown-ups skip the check. The library shows a grid of covers, with a Wayleaf placeholder when there is no cover.
- [ ] Result you see: searching "Peter Pan", adding it, deleting the contents and licence entries, approving, and seeing its cover in the library.
- [ ] Unit: a system spec with a stored Gutenberg fixture (no network) covers search, import, deleting an entry and approving. A model spec checks that a second grown-up adding the same book reuses the stored book and skips the check.
- [ ] Live: in the verify instance, add *Peter Pan* (Gutenberg 16) and *The Wonderful Wizard of Oz* (Gutenberg 55) from the real Gutenberg site. Pass if each shows exactly its real chapters after the check (17 for *Peter Pan*, 24 for *Oz*), with titles, and its cover appears in the library.
- [ ] Perf: time from clicking "add" to seeing the chapter list, for *Peter Pan*. Measure it, record the number, and fail if it is over 10 seconds.

## PR 3: reading groups and the chapter screen

- [ ] Depends on: PR 2.
- [ ] Files: `db/migrate/`, `app/models/` (`reading_group`, `age_range`, `activity_section`, `grown_up_book`, `book`), `app/controllers/`, `app/views/books/`, `app/views/reading_groups/`, `spec/`.
- [ ] Change: a `reading_groups` table (name, age range, score mode, chosen sections). The four age ranges and six activity sections as fixed lists in code. On a book's page, the grown-up creates, edits and removes named reading groups. A group's page shows the chapter list with numbers and titles, the six section checkboxes remembered from last time, and a "make pack" button that does nothing yet. Removing a book from the library removes the grown-up book and its groups, and the book follows only if it isn't in the catalog and no grown-up book points to it. The three-step first visit: pick a book, create a group, see the chapters with a hint on chapter 1.
- [ ] Result you see: two groups on *Peter Pan*, "Bedtime with Mia" (4 to 5) and "Saturdays with Leo" (8 to 10), each with its own chapter list and section choices.
- [ ] Unit: a system spec walks the first visit from an empty library. A model spec checks the removal rule for a catalog book and for an uploaded book.
- [ ] Live: in the verify instance, a new grown-up goes from empty library to a group's chapter list in three screens. Pass if the screenshots show exactly book, group, then chapters, and changing a group's age range persists after reload.
- [ ] Perf: n/a.

## PR 4: AI client, chapter analysis and reference sheets

- [ ] Depends on: PR 2.
- [ ] Files: `db/migrate/`, `app/models/` (`subject`, `look`, `sheet`, `chapter`), `app/services/ai/`, `app/jobs/`, `config/`, `spec/`.
- [ ] Change: one `Ai::Client` with an Anthropic adapter (text) and a Google adapter (images), each task naming its model in config as `provider:model`. `subjects`, `looks` and `sheets` tables. An "ensure chapter analysed" job that analyses earlier chapters first and stores the result on the chapter, and an "ensure sheet" job that draws a reference sheet for a look and age range. Both read what exists and make only what's missing, so running them twice changes nothing. The nameless retry from the trial is kept for refused images.
- [ ] Result you see: no new screen. In a console, asking for chapter 2 of *Peter Pan* at 4 to 5 analyses chapters 1 and 2 and leaves sheets for every character and place they introduce.
- [ ] Unit: job specs with recorded AI responses (no network) check the order of analysis, that a second run makes no calls, and that a refused image is retried without names.
- [ ] Live: in the verify instance, run the jobs for *Peter Pan* chapters 1 and 2 at 4 to 5 against the real APIs. Pass if every subject in those chapters has a drawn sheet attached, a second run makes zero API calls, and no sheet shows a character who first appears after chapter 2.
- [ ] Perf: API cost and wall time for that run. Record both as the baseline for PR 5.

## PR 5: make a pack

- [ ] Depends on: PR 3, PR 4.
- [ ] Files: `db/migrate/`, `app/models/` (`chapter_pack`, `picture`, `pack_section`), `app/jobs/`, `app/services/packs/`, `app/views/reading_groups/`, `spec/`.
- [ ] Change: `chapter_packs`, `pictures` and `pack_sections` tables. "Make pack" ensures the chapter pack for the chapter and age range, its 3 to 5 pictures, and the chosen sections, each section's activities taken from the activity table and written so they feel playful, never like homework. A plain spinner shows while it runs, and the chapter is marked ready when nothing it needs is pending. A refused picture leaves the pack finished without it. A second group with the same age range gets the stored pack immediately.
- [ ] Result you see: clicking "make pack" on chapter 1 shows a spinner, then the chapter shows as ready. A second 4 to 5 group sees chapter 1 already ready.
- [ ] Unit: job and system specs with recorded AI responses cover making a pack, reuse by a second group, and a refused picture.
- [ ] Live: in the verify instance, make *Peter Pan* chapter 1 for a 4 to 5 group against the real APIs, then open a second 4 to 5 group. Pass if the first shows ready with every picture drawn or marked refused, and the second shows ready with zero new API calls.
- [ ] Perf: wall time and API cost for one pack, with and without existing sheets. Fail if a pack with existing sheets takes more than 3 minutes.

## Prototype B: how PDFs are made

Throwaway scripts in `tmp/prototypes/pdf/`. They decide between drawing the PDF in Ruby (Prawn) and printing an HTML page to PDF with headless Chrome.

- [ ] Depends on: nothing.
- [ ] Builds: the same two pages (a reading guide and a picture page with a coloring page) both ways, on A4 and Letter.
- [ ] Result you see: four PDFs side by side.
- [ ] Verification: compare how they look in colour and in black and white, how long each takes, and how much code each needs. The owner picks one, and it goes into PR 6's brief.

## PR 6: pack preview and PDF download

- [ ] Depends on: PR 5, Prototype B.
- [ ] Files: `db/migrate/`, `app/models/` (`pack_choice`, `grown_up`), `app/services/packs/`, `app/controllers/`, `app/views/packs/`, `app/views/settings/`, `spec/`.
- [ ] Change: a `pack_choices` table. A preview page showing the pack's pictures, each with a "leave this out" switch, and a "try again" button on refused ones. The PDF opens with the reading guide, then the kids' pages for the chosen sections, each marked "for the grown-up" or "for the kids". The guide covers only the chosen sections, with the scoring paragraph for the group's score mode. The PDF is laid out for the grown-up's paper size (an A4 or Letter setting), prints well in black and white, and carries the "for family use only" notice. Downloading again keeps the choices, which can be changed at no cost.
- [ ] Result you see: a downloaded PDF for *Peter Pan* chapter 1 at 4 to 5, without the one picture left out.
- [ ] Unit: system specs cover leaving a picture out, changing sections, and switching score mode, each checking the PDF's text.
- [ ] Live: in the verify instance, download the pack in team mode on Letter, then in everyone-for-themselves mode on A4 with one picture left out. Pass if the page size, the scoring paragraph and the picture count differ exactly as chosen, and a greyscale render of each page is readable.
- [ ] Perf: time to build the PDF from stored parts. Fail if over 5 seconds.

## PR 7: uploaded books and generated covers

- [ ] Depends on: PR 4.
- [ ] Files: `app/services/books/`, `app/jobs/`, `app/controllers/`, `app/views/books/`, `spec/`.
- [ ] Change: EPUB and PDF upload, kept private to the account and never matched across accounts. EPUB chapters come from the book's own structure. PDF chapters come from the first method that works: bookmarks, then the table of contents, then headings, then Claude. Scanned PDFs are refused with a clear message. The book's own cover is used when there is one, a cover is generated as the last resort, and the Wayleaf placeholder is used if that fails too.
- [ ] Result you see: uploading an EPUB and a PDF, checking their chapter lists, and seeing their covers in the library.
- [ ] Unit: specs with small fixture files for EPUB, PDF with bookmarks, PDF without, and a scanned PDF.
- [ ] Live: in the verify instance, upload `tmp/books/peter-and-wendy.epub` (Standard Ebooks), `tmp/books/the-hobbit.epub`, and one real PDF provided by the owner. The EPUBs' tables of contents mix chapters with entries such as "Titlepage", "Colophon", "Author's Note" and "Copyright". Pass if, after the check, *Peter and Wendy* has exactly its 17 chapters and *The Hobbit* exactly its 19, each with its title, and removing an uploaded book deletes it and its files.
- [ ] Perf: time from upload to chapter list for each file. Record it.
- [ ] Owner action needed: provide one real PDF. The two EPUBs are already in `tmp/books/`, which git ignores. The arena run comparing PDF chapter methods, which product.md promises, happens here once the PDF exists.

## Not proven yet

- Gutenberg search: the plan assumes a public search API over the Gutenberg catalogue. It hasn't been checked, and PR 2 checks it first.
- Chapter detection by headings has only been tried on two books. PR 2's live run will show how far it generalises, and Claude may be needed as a fallback for Gutenberg books too.
- The cost and time limits in PR 5 and PR 6 are guesses until PR 4 records a baseline.
- Automatic flagging of scary pictures is not in any PR, as product.md says.
