# Concurrency checklist

Run this for any feature that writes data. A fast click that passes is not proof. Judge by the final database state, read with `psql "$DATABASE_URL"`, and compare it to the screen after the page settles.

Fire the writes on separate threads or processes, not one after another in a single browser session. `scripts/section_autosave.rb` shows the browser version, and `spec/support/concurrently.rb` the request-spec version.

## Overlap actions without timers

Timers are banned in the JavaScript the scripts run (`spec/lib/javascript_rules_spec.rb`).

- **Back to back.** Fire the clicks in one `execute_script`, such as `a.click(); b.click()`. That is a gap of about 0 ms.
- **Wider overlaps.** Hold a request at the network layer with `scripts/slow_network.rb`. `SlowNetwork.set(page, match: "/sections/", hold: [0])` holds the first matching request, the script clicks again while it is held, and `SlowNetwork.release(page, 0)` lets it go. `abort: "late"` lets a request the page aborted still reach the server afterwards, as a real slow network can. `SlowNetwork.log(page)` shows what was sent, held, aborted and answered.

## Check each

- **Double submit.** Click a submit button twice, or press Enter twice, as fast as possible. One record, one effect, and the button is disabled after the first click (`submit-once`). Include backup and `hidden` buttons, and every other way to send the same form. Then click a second time while the server is still working on the first request (`scripts/upload.rb` holds it with a table lock): clicks fired together can pass, because the browser drops the first request before sending it.
- **Two tabs.** Open every form that edits a record in two tabs, two browser windows of one session, with JavaScript and without it (send the form's own fields with curl for the no-JavaScript path, such as the group page's "Save choices"). In each:
  - Save a change in A, then save a different field in B. A's change must survive. B either saves only its own change or gets a clear message, keeps what was typed and overwrites nothing.
  - Save a change in A, then change the same field in B. B gets a clear message. Then press save again in B on purpose: A's other changes must still survive.
  - Autosaved controls get the same test: tick in A and B and compare the database. Also open A, change a box in B, then change the same box in A twice while another save in A is held: A's last click must reach the database.
- **Two holders of one book.** Sign in as two grown-ups who share a book and run the same action at once: approving chapters, adding the book, removing it. No duplicate rows, no error page, no half-applied state.
- **One holder, two tabs, removing.** Remove the same thing from two tabs, and create something under it in one tab while the other removes it. Remove a parent (a book) while one of its children (a group) is edited or removed in another tab: the removal must still happen. This race is narrow, so run it 8 to 10 times, or hold the child's request with `SlowNetwork` while the parent is removed. Then, from a tab opened before the removal, remove it again, save its edit form, tick its autosaved controls and create under it. No 500, 404 or 409: every loser lands on a page that explains itself.
- **Overlapping autosaves.** Tick one control twice and two controls once each, back to back. Then repeat with the first request held (**Slow network** below). Every control must end where the last click left it, and the screen must match the database.
- **Slow network.** Repeat the autosave and two-tab steps with requests held and released out of order. Following a link or submitting another form while a save is held must not lose it. Then run the late-abort case for each autosaved control X:
  1. hold a save of X (`SlowNetwork.set(page, match:, hold: [0], abort: "late")`);
  2. make the page abort it, by clicking X again or another control;
  3. re-tick X;
  4. release the held request last;
  5. expect X in the database and on screen to equal the last click.

  If the design never aborts a request (check `SlowNetwork.log` for "aborted"), report this case as "not applicable" with that reason, not as a pass.
- **Failed save.** Make every save fail four ways, for autosaved controls and for every form and button that writes (create and edit forms, remove buttons and "Sign out" included): offline (`SlowNetwork.offline(page, true)`), a 422 (a stale form token: sign out and back in from a second window of the same browser, then save in the first), a 500 (`SlowNetwork.set(page, match:, status: 500)`) and an expired session (delete the cookies). The screen must never keep a state the database lacks without saying so.
  - An autosaved control goes back to its saved state and a short message shows. With a stale token it reloads its page, which says why, and the next tick saves.
  - The button comes back with its label, a short message shows, and what was typed stays in the form. After the stale-token message, pressing save again works. A 422 that comes back to the same form keeps what was typed and shows a message. Where a case lands on another page instead (Rails' 422 page, sign-in), report what was lost.
  - An expired session lands on sign-in saying the user was signed out, never on "Not saved, try again.", which can never work. A save to a record another tab removed lands on a page that says it is gone. Keep the retry message for offline, 422 and 500.
- **Job can't be queued.** For every button that starts a job, make queuing fail once (in a request spec, `perform_later` raises), then click again. The first click may show an error, but the page shows no spinner without a job behind it, and the second click queues exactly one job.
- **Replay.** Send the same request twice, including a create sent again from the same rendered form (not a second form). The second one changes nothing and makes no second record.

## Pass

- The database equals the state the last action in each control asked for. Work out the expected state before you look.
- For every control this tab changed, the screen equals the database after the page settles, and again after a reload. A control only another tab changed may show its old state until a reload; that is not a finding.
- No request ends in a 500 in `$VERIFY_DIR/server.log` unless the step forced one. Copy the log lines into the evidence folder.

## Gotchas

- A race that passes once may still be there. Run each scenario at least twice.
- Wait for a held request to show in `SlowNetwork.log` before the next click, or the click may land before the request exists.
