# Adding a book from an EPUB or a PDF

A grown-up adds a book by uploading an EPUB or a PDF, checks its chapter list, and sees its cover in the library. Gutenberg EPUBs, and uploads the owner made public, join a shared catalog that other grown-ups find by search. Any other upload stays private.

## Sub-features

- `upload` `POST /books` parses the file in the request, choosing the reader by the file's first bytes, never its name. A refused file redirects back to `/books/new` with the reason. The form carries a `creation_token`: the same file sent twice from one rendered form opens the book it already made, and opening the page again allows a second copy.
- `upload-pdf` a PDF's chapters come from its bookmarks, then its printed contents page, then its headings. Headings win over a list that misses most of the numbered chapters, and a heading such as "1. The Fox" counts only when it is clearly larger than the text. A PDF that is locked, scanned, damaged, too long or with no chapters to find is refused with the reason. Page text is read in a child process with a deadline (`Pdf::ChildProcess`). A PDF book is private and shows the placeholder cover.
- `public-book` only the owner (`GrownUp::OWNER_EMAIL`) sees an unticked "Make this book public" box above the upload button. Ticked, the book joins the catalog once its chapters are approved. The server ignores a `public` param from anyone else. The same file sent again from the same form with the box ticked (go back, tick, pick the file) makes the existing book public without a second copy, and an unticked resend never makes it private. After "This page was open too long", or when Wayleaf refuses the file (locked, scanned, or not a book at all), the box is still ticked, and the next file is saved as public. Look at search results as the second grown-up too, with a long title and author: at 375 px the "Add to my library" button drops under them.
- `chapter-check` `GET /books/:id/chapters` lists number, title and first line. Each row has a "Remove" checkbox. Rows that don't look like chapters (`FrontOrBackMatter`: known front and back matter titles, and at the start or end of the book a page that holds only its own title or opens with its title and the book's author) and don't hold a chapter's worth of text open already ticked. A short page that fits neither stays unticked, because it may be a chapter. Ticked rows show struck through with no server call (a CSS `:has(:checked)` state that only a real browser shows: tick a row, screenshot, untick it, screenshot). "Approve chapter list" posts the ticked ids, and in one transaction deletes them, renumbers the rest from 1 and sets `chapters_approved_at`. Ticking every row is refused. If the book was already approved with a different chapter list (another holder won, or the page was stale), the redirect to the library shows an alert saying the ticks were not applied and the book kept the chapter list already approved; an identical double submit shows the normal notice.
- `catalog-search` `GET /books/new?q=<words>` searches approved catalog books, Gutenberg and public. Without `q` it shows the well-loved classics already in the catalog.
- `gutenberg-link` when search finds nothing, a link to `https://www.gutenberg.org/ebooks/search/?query=<words>` shows twice: in the "Nobody has added a book matching" message and next to the upload form.
- `add-catalog-book` "Add to my library" posts `POST /grown_up_books`, with no chapter check.
- `library-grid` `GET /` shows a cover grid, with a placeholder for books without a cover.

## How to get to it (user POV)

- Sign in, click "+ Add a book", search, or click "Choose an EPUB or PDF to upload" and pick a file. Picking the file uploads it: there is no second button, except inside `%noscript`, or when a file was picked before the page's JavaScript was ready.
- A second grown-up is needed for catalog checks. Fake Google always signs in as one person per server, so `launch_second.sh` starts a second server on `VERIFY_PORT + 1`, against the same database, with `WAYLEAF_FAKE_GOOGLE_NAME`, `WAYLEAF_FAKE_GOOGLE_EMAIL` and `WAYLEAF_FAKE_GOOGLE_UID` set (defaults: Sam Lee, `second@example.com`). Only development honours these variables.

## Driving it

- Copy the test books into `tmp/books/` (git-ignored): `gutenberg-16-peter-pan.epub`, `gutenberg-55-oz.epub`, `peter-and-wendy.epub`, `the-hobbit.epub`.
- Export `WAYLEAF_FAKE_GOOGLE=true`, run `launch.sh`, then `launch_second.sh`.
- Run `scripts/add_book.sh adding-a-book`. It drives both grown-ups in headless Chrome, finding elements by label, text and id, and prints `ADD-BOOK PASS`. It saves screenshots, the chapter lists as text and `results.txt` (including the upload-to-chapter-list time per book) to `tmp/verify-evidence/adding-a-book/`.
- The script checks that exactly the non-chapters open ticked (and ticks then unticks one real Peter Pan chapter), checks nothing is deleted before approving, then reads the saved positions with `psql`. Expected chapter counts after approving: Peter Pan 17, Oz 24, Peter and Wendy 17, The Hobbit 19.
- For a PDF, make fixtures with `spec/support/pdf_builder.rb` (`PdfBuilder`, `scanned_pdf`, `damaged_pdf`, `nested_forms_pdf`, `PeterPanPdf.options`) from `RAILS_ENV=test bin/rails runner`, after `require "rspec/core"`, and upload them in Chrome with `attach_file("book_file", path, make_visible: true)`.
- Run `scripts/upload.sh upload` for the upload form alone: a second click while the server has the first upload, offline, a 500, a stale token and an expired session. It prints `UPLOAD PASS`.
- Check the data too: `psql "$DATABASE_URL" -c "select title, gutenberg_id, public, chapters_approved_at is not null as approved from books"`.
- For `public-book`, run `launch.sh` with `WAYLEAF_FAKE_GOOGLE_EMAIL` set to the owner's email (the value of `GrownUp::OWNER_EMAIL`), then `launch_second.sh` for someone else. Make an EPUB with `scripts/make_epub.rb`, tick the box, pick the file, approve the chapters, then search for it and add it as the second grown-up. Look at the form as both of them at 375 and 1280 px.

## Gotchas

- Never commit a PDF of a book that is in copyright, or any text from one.
- Never commit the Hobbit or Peter and Wendy. Only the Gutenberg Peter Pan is a committed fixture, in `spec/fixtures/files/`.
- The upload is parsed in the request, so the time to the chapter list is the request time. Pass if Peter Pan is under 10 seconds.
- `cleanup.sh` also stops the second server.
