# Submitting a form only once

The `submit-once` Stimulus controller (`app/javascript/controllers/submit_once_controller.js`) stops a double click from sending a form twice. On submit it disables the form's button and swaps its label for a busy label. When the page comes back from the browser's back-forward cache (`pageshow` with `persisted`), it restores the button and its label. No request spec can check this, so it is checked live.

## Sub-features

- `disable-on-submit` "Approve chapter list" (`/books/:id/chapters`) reads "Approving…". "Add to my library" (search results) reads "Adding…". The reading group form (`/grown_up_books/:id/reading_groups/new` and `/reading_groups/:id/edit`) reads "Saving…". "Remove group" and "Remove book" read "Removing…" once the confirm is accepted, and "Sign out" reads "Signing out…".
- `single-post` a double click sends exactly one `POST`.
- `restore-on-back` pressing Back to the form restores the enabled button with its original label.

## How to get to it (user POV)

- Sign in with fake Google, open "+ Add a book" and choose an EPUB from `tmp/books/`, which uploads it at once (the `file-upload` controller, not this one). Then double-click "Approve chapter list" on the chapter check.

## Driving it

- Launch as in [Adding a book](./adding-a-book.md), then write a script next to `scripts/browse.rb` that reuses its Capybara session (see `scripts/add_book.rb` for the sign-in, upload and approve steps).
- Count submissions: before clicking, run `page.execute_script("window.posts = 0; document.addEventListener('submit', (e) => { window.posts += 1 })")`. Double-click the button with `find_button("Approve chapter list").double_click`. Pass if `window.posts` is 1 and the button is disabled with the busy label.
- Check the server side: `grep "chapter_approval" log/development.log` shows one `POST` per double click.
- Back: after the upload lands on the chapter list, call `page.go_back`. Pass if the upload button reads "Choose an EPUB or PDF to upload" again and picking a file uploads it.

## Gotchas

- Turbo is off on "Add to my library" and "Sign in with Google" (`data-turbo="false"`), so the submit is a full page load. Screenshot right after the click. The chapter check goes through Turbo, so a stale form token keeps the ticks (`scripts/write_failures.sh`).
- Headless Chrome may not use the back-forward cache. If the restored button still shows the busy label after Back, report it with a screenshot instead of calling it verified.
