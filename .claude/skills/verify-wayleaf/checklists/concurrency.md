# Concurrency checklist

Run this for any feature that writes data. A fast click that passes is not proof. Judge by the final database state, read with `psql "$DATABASE_URL"`, and compare it to the screen after the page settles.

Fire the writes on separate threads or processes, not one after another in a single browser session. `scripts/section_autosave.rb` shows the browser version, and `spec/support/concurrently.rb` the request-spec version.

## Overlap actions without timers

Timers are banned in the JavaScript the scripts run (`spec/lib/javascript_rules_spec.rb`).

- **Back to back.** Fire the clicks in one `execute_script`, such as `a.click(); b.click()`. That is a gap of about 0 ms.
- **Wider overlaps.** Hold a request at the network layer with `scripts/slow_network.rb`. `SlowNetwork.set(page, match: "/sections/", hold: [0])` holds the first matching request, the script clicks again while it is held, and `SlowNetwork.release(page, 0)` lets it go. `abort: "late"` lets a request the page aborted still reach the server afterwards, as a real slow network can. `SlowNetwork.log(page)` shows what was sent, held, aborted and answered.

## Check each

- **Double submit.** Click a submit button twice, or press Enter twice, as fast as possible. One record, one effect, and the button is disabled after the first click (`submit-once`).
- **Two tabs.** Open every form that updates a whole record (such as the reading group edit form) in two tabs, two browser windows of one session. Save a change in A, then save a different field in B. B must get a clear message, keep what was typed, and overwrite nothing. Autosaved controls get the same test: tick in A and B and compare the database.
- **Two holders of one book.** Sign in as two grown-ups who share a book and run the same action at once: approving chapters, adding the book, removing it. No duplicate rows, no error page, no half-applied state.
- **One holder, two tabs, removing.** Remove the same thing from two tabs, and create something under it in one tab while the other removes it. No 500, the loser lands on a page that explains itself.
- **Overlapping autosaves.** Tick one control twice and two controls once each, back to back. Then repeat with the first request held (**Slow network** below). Every control must end where the last click left it, and the screen must match the database.
- **Slow network.** Repeat the autosave and two-tab steps with requests held and released out of order, and with an aborted request that still arrives late. Following a link or submitting another form while a save is held must not lose it.
- **Failed save.** Make a save fail four ways: offline (`SlowNetwork.offline(page, true)`), a 422 (a stale form token), a 500 (`SlowNetwork.set(page, match:, status: 500)`) and an expired session (delete the cookies). The screen must never keep a state the database lacks without saying so: the control goes back to its saved state and a short message shows.
- **Replay.** Send the same request twice. The second one changes nothing.

## Pass

- The database equals the state the last action in each control asked for. Work out the expected state before you look.
- The screen equals the database after the page settles, and again after a reload.
- No request ends in a 500 in `$VERIFY_DIR/server.log` unless the step forced one. Copy the log lines into the evidence folder.

## Gotchas

- A race that passes once may still be there. Run each scenario at least twice.
- Wait for a held request to show in `SlowNetwork.log` before the next click, or the click may land before the request exists.
