# Concurrency checklist

Run this for any feature that writes data. A fast click that passes is not proof. Judge by the final database state, read with `psql "$DATABASE_URL"`, and compare it to the screen after the page settles.

Fire the writes on separate threads or processes, not one after another in a single browser session. `scripts/section_autosave.rb` shows the browser version, and `spec/support/concurrently.rb` the request-spec version.

## Check each

- **Double submit.** Click a submit button twice, or press Enter twice, as fast as possible. One record, one effect, and the button is disabled after the first click (`submit-once`).
- **Two tabs.** Open the same page in two tabs (two browser sessions) and save in both. The later save must not silently undo a different field the earlier one changed.
- **Two holders of one book.** Sign in as two grown-ups who share a book and run the same action at once: approving chapters, adding the book, removing it. No duplicate rows, no error page, no half-applied state.
- **Overlapping autosaves.** Tick or edit one control twice and two controls once each, 0 to 30 ms apart. Every control must end where the last click left it, and the screen must match the database.
- **Replay.** Send the same request twice. The second one changes nothing.

## Pass

- The database equals the state the last action in each control asked for. Work out the expected state before you look.
- The screen equals the database after 3 seconds, and again after a reload.
- No request ends in a 500 in `tmp/verify/server.log`. Copy the log lines into the evidence folder.

## Gotchas

- Use JavaScript `setTimeout` clicks for gaps under 50 ms, because driver clicks are too slow.
- A race that passes once may still be there. Run each scenario at least twice.
