# Wayleaf verification map

This map lists only what is built. Add a feature file when its route or job exists.

Paths below are relative to `.claude/skills/verify-wayleaf/`. If a path can't be reached, report the command you tried and the missing precondition. Do not report it as verified through another entry point.

## Features

- [Health check](./health-check.md): `GET /up`.
- [The landing page](./landing.md): `GET /` signed out.
- [Sign in and the library](./sign-in.md): `GET /settings` signed out redirects to `/sign_in`, then the fake Google sign-in lands on the empty library.
- [Submitting a form only once](./submit-once.md): the `submit-once` Stimulus controller on the upload, approve and add-to-library forms.
- [Adding a book from an EPUB or a PDF](./adding-a-book.md): `GET /books/new`, `POST /books`, `GET /books/:id/chapters`, `POST /books/:id/chapter_approval`, `POST /grown_up_books`, and the library cover grid.
- [Reading groups and the chapter screen](./reading-groups.md): `GET /grown_up_books/:id`, `/grown_up_books/:id/reading_groups/new`, `GET/PATCH/DELETE /reading_groups/:id`, `DELETE /grown_up_books/:id`, and the `section-autosave` section checkboxes. `bin/verify-all` runs its scripts in order.
- [AI chapter analysis and reference sheets](./ai-sheets.md): `EnsureChapterSheetsJob`, `EnsureChapterAnalysedJob` and `EnsureSheetJob`, run against the real APIs with a cost cap. No route.
- [Making a pack](./making-a-pack.md): `POST /reading_groups/:id/chapters/:chapter_id/pack`, `MakePackJob`, `EnsurePictureJob`, `EnsureSectionJob`, and the live row over Turbo Streams.
- [Previewing and downloading a pack](./pack-preview.md): `GET /reading_groups/:id/chapters/:chapter_id/pack` and `/pack/pdf`, `PATCH /reading_groups/:id/pictures/:picture_id`, `POST .../pictures/:picture_id/retry`, `RetryPictureJob`, `GET/PATCH /settings`, and the `picture-autosave` switches.

Browser-only behaviour has no spec: Wayleaf bans system specs (`Wayleaf/NoSystemSpecs`), so these feature files are where it is checked.

## Not built yet

Everything else in `docs/product.md`. `scripts/ai_chapter_run.sh` and `scripts/pack_run.sh` run the AI jobs with the inline adapter, in their own process and not in `bin/jobs`, to guard the spend.
