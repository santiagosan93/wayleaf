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
| PR 2 | Add a book from an EPUB, check its chapter list | PR 1 |
| PR 3 | Reading groups and the chapter screen | PR 2 |
| PR 4 | AI client, chapter analysis, reference sheets | PR 2 |
| PR 5 | Make a pack | PR 3, PR 4 |
| Prototype B | Decide how PDFs are made | none |
| PR 6 | Pack preview and PDF download | PR 5, Prototype B |
| PR 7 | Upload PDF books, generated covers | PR 4 |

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
- [x] Unit: a request spec signs in through OmniAuth's test mode and sees the empty library. Signing out returns to the sign-in page.
- [x] Live: launch with `verify-wayleaf`, sign in through the OmniAuth test mode the verify instance enables, and screenshot the empty library. Pass if the library page shows the grown-up's name and a signed-out request to `/` redirects to sign-in.
- [x] Perf: n/a, no heavy work.
- [x] Owner action needed: a Google OAuth client ID and secret, stored in `.env` by the owner as `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`. Live verification uses test mode, so it does not need them.

## PR 2: add a book from an EPUB and check its chapter list

Landed on 2026-12-22 as GitHub PR #10.

- [x] Depends on: PR 1.
- [x] Files: `db/migrate/`, `app/models/` (`book`, `chapter`, `grown_up_book`), `app/services/epub/`, `app/controllers/`, `app/views/books/`, `app/views/library/`, `spec/`.
- [x] Change: `books`, `chapters` and `grown_up_books` tables. EPUB upload, with a DRM-locked file refused with a clear message. Wayleaf reads the chapter list from the EPUB's table of contents and the cover from inside the file. An EPUB whose identifier names a Gutenberg book (`http://www.gutenberg.org/<id>`) joins the catalog, stored once by `gutenberg_id`. Any other EPUB stays private to the grown-up who uploaded it. Search looks only at catalog books, with a shortlist of well-loved classics shown before typing: a fixed list of Gutenberg ids, showing those already in the catalog. When search finds nothing, it links to Gutenberg's own search for the same words, next to the upload button. Wayleaf never calls gutenberg.org itself. The first grown-up to add a book sees its chapter list (number, title, first line), marks entries that aren't chapters, and approves it, which removes the marked entries and numbers the rest from 1. Later grown-ups adding a catalog book skip the check. The library shows a grid of covers, with a Wayleaf placeholder when there is none.
- [x] Result you see: searching "Peter Pan" finds nothing and shows the Gutenberg link. After downloading the EPUB there, uploading it, ticking the title, contents and licence entries, and approving, its cover shows in the library. A second grown-up then finds *Peter Pan* in search and adds it with one click.
- [x] Unit: request specs with stored EPUB fixtures (Gutenberg's *Peter Pan* and a small non-Gutenberg EPUB) cover upload, approving with an entry left unticked, approving with entries ticked, a second grown-up finding the catalog book without a check, a non-Gutenberg upload staying out of other grown-ups' search, and a DRM-locked file being refused. A model spec checks that uploading a Gutenberg book already in the catalog reuses the stored book.
- [x] Live: in the verify instance, upload Gutenberg's *Peter Pan* and *The Wonderful Wizard of Oz* (`tmp/books/gutenberg-16-peter-pan.epub` and `tmp/books/gutenberg-55-oz.epub`, downloaded by hand from gutenberg.org), plus `tmp/books/peter-and-wendy.epub` (Standard Ebooks) and `tmp/books/the-hobbit.epub`. Their tables of contents mix chapters with entries such as the title, "Contents", "Colophon" and the Gutenberg licence. Pass if, after the check, each book has exactly its real chapters with titles (17 for *Peter Pan*, 24 for *Oz*, 17 for *Peter and Wendy*, 19 for *The Hobbit*) and its cover in the library, a second grown-up finds the two Gutenberg books in search and adds them without a check, and the other two stay out of that grown-up's search.
- [x] Perf: time from upload to seeing the chapter list, for *Peter Pan*. Measure it, record the number, and fail if it is over 10 seconds. Measured 0.14 s in headless Chrome (24 ms on the server).

## PR 3: reading groups and the chapter screen

- [x] Depends on: PR 2.
- [x] Files: `db/migrate/`, `app/models/` (`reading_group`, `age_range`, `activity_section`, `grown_up_book`, `book`), `app/controllers/`, `app/views/grown_up_books/`, `app/views/reading_groups/`, `app/javascript/controllers/`, `spec/`.
- [x] Change: a `reading_groups` table (name, age range, score mode, chosen sections). The four age ranges and six activity sections as fixed lists in code. On a book's page (`/grown_up_books/:id`, the grown-up's own entry, reached from the library cover), the grown-up creates, edits and removes named reading groups. A group's page shows the chapter list with numbers and titles, the six section checkboxes remembered from last time, and a "make pack" button that does nothing yet (rendered disabled, one per chapter). Removing a book from the library removes the grown-up book and its groups, and the book follows only if it isn't in the catalog and no grown-up book points to it. The three-step first visit: pick a book, create a group, see the chapters with a hint on chapter 1.
- [x] Result you see: two groups on *Peter Pan*, "Bedtime with Mia" (4 to 5) and "Saturdays with Leo" (8 to 10), each with its own chapter list and section choices.
- [x] Unit: a request spec walks the first visit from an empty library. A model spec checks the removal rule for a catalog book and for an uploaded book.
- [x] Live: in the verify instance, a new grown-up goes from empty library to a group's chapter list in three screens. Pass if the screenshots show exactly book, group, then chapters, and changing a group's age range persists after reload.
- [x] Perf: n/a.

## PR 4: AI client, chapter analysis and reference sheets

- [x] Depends on: PR 2.
- [x] Files: `db/migrate/`, `app/models/` (`subject`, `look`, `sheet`, `chapter`), `app/services/ai/`, `app/jobs/`, `config/`, `spec/`.
- [x] Change: one `Ai::Client` with an Anthropic adapter (text) and a Google adapter (images), each task naming its model in config as `provider:model`. `subjects`, `looks` and `sheets` tables. An "ensure chapter analysed" job that analyses earlier chapters first and stores the result on the chapter, and an "ensure sheet" job that draws a reference sheet for a look and age range. Both read what exists and make only what's missing, so running them twice changes nothing. The nameless retry from the trial is kept for refused images.
- [x] Result you see: no new screen. In a console, asking for chapter 2 of *Peter Pan* at 4 to 5 analyses chapters 1 and 2 and leaves sheets for every character, place and object that appears in chapter 2.
- [x] Unit: job specs with recorded AI responses (no network) check the order of analysis, that a second run makes no calls, and that a refused image is retried without names.
- [x] Live: in the verify instance, run the jobs for *Peter Pan* chapters 1 and 2 at 4 to 5 against the real APIs. Pass if every subject present in those chapters has a drawn sheet attached, a second run makes zero API calls, and no sheet shows a character who first appears after chapter 2.
- [x] Perf: API cost and wall time for that run. Record both as the baseline for PR 5.
- Unit result: 24 new examples across `spec/jobs/` and `spec/services/` (analysis order, second run makes no calls, refused image retried without names, refused twice is `refused`, no sheet for a later subject, second look from the chapter where it changes). No network: WebMock blocks it and a fake adapter replays recorded responses from `spec/fixtures/ai/`.
- Live result (2026-12-22, *Peter Pan* chapters 1 and 2, age range 4 to 5, `claude-opus-5-5` and `gemini-3.1-flash-image`): 2 analysis calls found 16 subjects (11 introduced in chapter 1, 5 in chapter 2). All 16 have a drawn sheet. One image was refused with names and drawn by the nameless retry. The second run made 0 API calls. No sheet belongs to a subject first seen after chapter 2.
- Perf baseline for PR 5: total US$1.52 and 191 s wall time, run one sheet at a time. Measured per call: chapter analysis US$0.064 to 0.093 (6.9k to 7.5k input tokens, 1.7k to 3.3k output tokens, 16 to 40 s); reference sheet US$0.085 per drawn image (about 170 input and 1,400 output tokens, 8 s, drawn from `usageMetadata`); a refused attempt about US$0.0001 (prompt tokens only, 7 s). Rates used: Opus 5.5 US$4 in and US$20 out per MTok, Flash Image US$0.50 in and US$60 out per MTok. A new age range for the same chapters costs about US$1.36 in sheets and no analysis.
- Seen in the sheets: the analysis calls "Peter's shadow" and "strange light" subjects (the light was drawn as a boy), "Neverland" shows a pirate ship before the book reaches it, and one object sheet drew a label that spells out text. These are for PR 5's analysis prompt to tighten.


## PR 5: make a pack

- [x] Depends on: PR 3, PR 4.
- [x] Files: `db/migrate/`, `app/models/` (`chapter_pack`, `picture`, `pack_section`), `app/jobs/`, `app/services/packs/`, `app/views/reading_groups/`, `spec/`.
- [x] Change: `chapter_packs`, `pictures` and `pack_sections` tables. "Make pack" ensures the chapter pack for the chapter and age range, its 3 to 5 pictures, and the chosen sections, each section's activities taken from the activity table and written so they feel playful, never like homework. A plain spinner shows while it runs, and the chapter is marked ready when nothing it needs is pending. A refused picture leaves the pack finished without it. A second group with the same age range gets the stored pack immediately.
- [x] Result you see: clicking "make pack" on chapter 1 shows a spinner, then the chapter shows as ready. A second 4 to 5 group sees chapter 1 already ready.
- [x] Unit: job and request specs with recorded AI responses cover making a pack, reuse by a second group, and a refused picture.
- [x] Live: in the verify instance, make *Peter Pan* chapter 1 for a 4 to 5 group against the real APIs, then open a second 4 to 5 group. Pass if the first shows ready with every picture drawn or marked refused, and the second shows ready with zero new API calls.
- [x] Perf: wall time and API cost for one pack, with and without existing sheets. Fail if a pack with existing sheets takes more than 3 minutes.
- Unit result: 423 examples green, including job specs for a cold pack, reuse by a second group and a refused picture, request specs for every state, and concurrency specs for double clicks and removal races.
- Live result: Peter Pan chapter 1 at 4 to 5, real Anthropic and Google APIs. Cold pack: 1 analysis, 10 sheets, 1 scene plan, 6 pictures (5 scenes and 1 coloring page), 6 sections, all drawn or written, none refused. A second 4 to 5 group saw it ready with 0 new calls. Evidence in `tmp/verify-evidence/pr5/` (`live-run1`, `live-ui`).
- Perf (rates: Opus 5.5 US$4 in and US$20 out per MTok, Flash Image US$0.50 in and US$60 out per MTok, from `usageMetadata`): cold pack about US$1.85 and about 5 minutes with one call at a time. Warm pack (analysis and sheets kept): 13 calls, US$0.93, 210.6 s one call at a time, but 52 s from click to last write through the app, where the jobs run side by side. The 3 minute limit is judged on the app figure. Per call: scene plan US$0.05 (12 to 16 s), picture US$0.086 to 0.097 (8 to 13 s), section US$0.043 to 0.083 (8 to 36 s). Total real spend for the PR about US$3.9, including hung and aborted calls.
- Seen in the pictures: characters match their sheets, the "strange light" is drawn as a light and not a boy (PR 4's prompt fix works), the coloring page is clean line art with no text, only the first scene (a garden) is an opening picture and Peter appears only in scene 5. Findings, all low: garbled text-like scribbles on a paper in picture 3, a morning moment drawn at night, and 2 beds on the nursery sheet against 3 in the scenes.
- For PR 6: the scene plan stores `names` per scene and the coloring page, the sections store activities with `picture_positions`, and pictures are numbered by `position`.

## Prototype B: how PDFs are made

Throwaway scripts in `tmp/prototypes/pdf/`. They decide between drawing the PDF in Ruby (Prawn) and printing an HTML page to PDF with headless Chrome.

- [x] Depends on: nothing.
- [x] Builds: the same two pages (a reading guide and a picture page with a coloring page) both ways, on A4 and Letter.
- [x] Result you see: four PDFs side by side.
- [ ] Verification: compare how they look in colour and in black and white, how long each takes, and how much code each needs. The owner picks one, and it goes into PR 6's brief.

- Result (2026-12-24, [report](../tmp/prototypes/pdf/REPORT.md), local): three pages built each way on A4 and Letter. Prawn took 0.12 s from a cold process and about 0.020 s warm in 167 lines. Headless Chrome took 0.58 s cold and 0.054 s warm in 116 lines. Both made 3 pages of about 1.1 MB that look nearly the same in colour and greyscale.
- Picked: **Prawn**, by the lead with the owner's permission, not by the owner, so the verification box stays open and the owner may overrule it. Everything Prawn-specific is in `app/services/packs/pdf.rb` and `app/services/packs/pdf/`.

## PR 6: pack preview and PDF download

- [x] Depends on: PR 5, Prototype B.
- [x] Files: `db/migrate/`, `app/models/` (`left_out_picture`, `grown_up`), `app/services/packs/`, `app/controllers/`, `app/views/packs/`, `app/views/settings/`, `spec/`.
- [x] Change: a `left_out_pictures` table. A preview page showing the pack's pictures, each with a "leave this out" switch, and a "try again" button on refused ones. The PDF opens with the reading guide, then the kids' pages for the chosen sections, each marked "for the grown-up" or "for the kids". The guide covers only the chosen sections, with the scoring paragraph for the group's score mode. The PDF is laid out for the grown-up's paper size (an A4 or Letter setting), prints well in black and white, and carries the "for family use only" notice. Downloading again keeps the choices, which can be changed at no cost.
- [x] Result you see: a downloaded PDF for *Peter Pan* chapter 1 at 4 to 5, without the one picture left out.
- [x] Unit: request specs cover leaving a picture out, changing sections, and switching score mode, each checking the PDF's text.
- [x] Live: in the verify instance, download the pack in team mode on Letter, then in everyone-for-themselves mode on A4 with one picture left out. Pass if the page size, the scoring paragraph and the picture count differ exactly as chosen, and a greyscale render of each page is readable.
- [x] Perf: time to build the PDF from stored parts. Fail if over 5 seconds.
- Unit result: 545 examples green. Request specs cover leaving a picture out, chosen sections, score mode and paper size by reading the PDF's text, page size and picture count, plus concurrency and removal-race specs for preview, leave-out and try again.
- Live result (2026-12-24, real APIs): the pack was copied, read only, from the owner's development database. It was chapter 1 of *The Hobbit* at 4 to 5, not *Peter Pan*. Its sixth section (thinking and talking) had never been requested, so "Make pack" wrote it (6.9 s). Team mode on Letter gave 6 pictures, and everyone for themselves on A4 with one left out gave 5. Each page was looked at in colour and greyscale. The guide runs to 2 pages at 10pt. A refused picture was drawn again by "try again". 2 paid calls, about US$0.17.
- Perf result: the server built the PDF in 143 to 205 ms (click to file about 0.3 s).

## PR 7: PDF books and generated covers

- [x] Depends on: PR 4.
- [ ] Files: `app/services/pdf/`, `app/jobs/`, `app/controllers/`, `app/views/books/`, `spec/`.
- [ ] Change: PDF upload, private to the account like any non-Gutenberg upload. EPUB upload already landed in PR 2. PDF chapters come from the first method that works: bookmarks, then the table of contents, then headings, then Claude. Scanned PDFs are refused with a clear message. A book with no cover of its own gets a generated cover as the last resort, and the Wayleaf placeholder if that fails too.
- [ ] Result you see: uploading a PDF, checking its chapter list, and seeing its cover in the library.
- [x] Unit: specs with small fixture files for a PDF with bookmarks, a PDF without, and a scanned PDF.
- [ ] Live: in the verify instance, upload one real PDF provided by the owner. Pass if, after the check, it has exactly its real chapters with titles, a book without a cover gets a generated one, and removing an uploaded book deletes it and its files.
- [x] Perf: time from upload to chapter list. Record it.
- [x] Owner action needed: provide one real PDF. The arena run comparing PDF chapter methods, which product.md promises, happens here once the PDF exists.
- First slice, PDF upload (2026-12-26): upload, chapter check and everything after it work for a PDF. Still to build: Claude as the fourth chapter method, and covers (both the one inside a PDF and the generated one). A PDF book shows the Wayleaf placeholder. The unticked boxes above wait for those.
- How it reads: `pdf-reader` runs in a child process with a 20 s deadline, because it has an unpatched CPU exhaustion advisory (CVE-2026-159134). A file is refused over 50 MB, 1,000 pages, 30 MB of unpacked page data, 500 chapters or 5,000,000 characters. A read that passes the deadline says Wayleaf ran out of time, saves nothing and asks the grown-up to try again or use the EPUB.
- Unit result: the PDFs are made by Prawn inside the specs (`spec/support/pdf_builder.rb`). *Peter Pan* made into a PDF gives its 17 chapters with every paragraph, from bookmarks and from headings alone.
- Live result: the owner's PDF (508 pages, 10 MB, nested bookmarks) gave the Prologue, Book One's 12 chapters and Book Two's 10, each matching the file's text letter for letter. Title and contents pages, the two "BOOK" pages, maps, the list of other works and the copyright page opened ticked. Three front notes did not, so the grown-up ticks them. A pack was made with the fake AI, and removing the book deleted its chapters and files.
- Perf result, in the running app on an M-series Mac, pick to chapter list, 5 runs: the owner's PDF 6.6 s (6.3 to 6.8), with the reading process peaking at about 70 to 80 MB and the web process growing from 215 MB to 358 MB over the five. The *Peter Pan* PDFs about 1.1 s, peaking at 33 MB.
- Reading fixes (2026-12-27), each with a spec that failed first. Running headers that name a chapter no longer become chapters. A dropped capital opens the right line. Chapters under a bookmark for the whole book are found when other bookmarks stand beside it. A named prologue or epilogue is its own entry. Words set close together in a PDF without stored spaces stay apart. The owner's PDF gave the same titles and text before and after.
- Checked on 11 public-domain PDFs, 9 from Planet eBook and 2 from Project Gutenberg. *A Christmas Carol*, *Treasure Island* and *The Jungle Book* were refused before and now give their chapters. The dropped capitals that opened chapters in the wrong line are right.
- Perf again, same Mac and file, 7 runs before and 7 after: 5.8 s and 5.9 s. The reading process still peaks at about 76 MB.
- Type size as evidence (2026-12-27), with specs that failed first. Some PDFs lost real chapters inside the entry before them. The rule now:
  - "Chapter 2 The Middle" is a heading when its line is at least 1.15 times the size of the text. At the text's own size the old, stricter rule stands.
  - A list from headings needs two numbered chapters on two pages. A prologue and an epilogue alone are refused.
  - When no headings say "chapter", large lines such as "1. The Fox", "IV" or "Two" count, but only if they run 1, 2, 3 with no gap or repeat, each on its own page, over at least a fifth of the book.
  - Headings replace bookmarks or a contents page only when their numbered chapters fill at least half the book and are at least one and a half times as many as the list's own entries among them. Numbers without the word "chapter" also need the list to have no other entry among them.
- Checked before and after on 14 public-domain PDFs, two *Peter Pan* PDFs and the owner's PDF: every title and all text are the same as uploaded. With headings alone, *Treasure Island*, *The Time Machine* and *Relativity* were refused before and now give their chapters.
- Perf with type size, same Mac and file, pick to chapter list in the running app, 9 uploads with the old code and 9 with the new: 5.88 s and 5.89 s. A made-up 400-page PDF with 8,000 heading-like lines was refused in 1.8 s.
- Known limits of type size: headings at the text's own size, or less than 1.15 times it, still need the strict form. A book with no bookmarks whose named chapters hold large sections numbered straight through gives the sections, not the chapters. A PDF whose headings Wayleaf can't read keeps stray bookmarks as its list.
- Known limits: when two chapters start on one page and its header names the second, the header is listed as a chapter. Two books in one PDF, each about half of it, can stay one entry each. A book title that runs along the top of only a few nearby pages can stay in the text.
- Reads at once, on the same 18-core Mac: two or three reads of the owner's PDF each took under 7 s, with the web and reading processes adding up to about 500 MB and 620 MB. With three, another page waited 5 s for a free thread. Heroku has not been measured. A Basic dyno has 512 MB and one shared CPU share, so reads at once are expected to be slower there and to swap from about two. Reading one PDF at a time per process, or reading in a background job, would address that. Neither is built.
- Method comparison on the owner's PDF, one book only: bookmarks found all 22 chapters. With bookmarks ignored, headings found the same 22 and the Prologue. Its printed contents page has no page numbers, so the contents method found nothing. The order stays.

## Not proven yet

- Chapter lists from EPUB tables of contents were checked on four books: Gutenberg's *Peter Pan* and *Oz*, Standard Ebooks' *Peter and Wendy*, and *The Hobbit*. Other EPUBs may nest or split chapters differently. The chapter check only covers removing entries, and a chapter cut in the wrong place can't be fixed in the first version.
- The catalog trusts the first uploaded copy of each Gutenberg book, as product.md says.
- The time limits in PR 6 are guesses until it records its own baseline.
- Automatic flagging of scary pictures is not in any PR, as product.md says.
