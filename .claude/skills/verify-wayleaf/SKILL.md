---
name: verify-wayleaf
description: Launch Wayleaf (Rails 8 web app, Postgres) on an isolated port and database, check it is healthy, drive it in headless Chrome or curl like a user, and capture screenshots and HTTP transcripts as proof. Use whenever you need to confirm a Wayleaf change works in the real running app, not just in tests.
---

# Verify Wayleaf

Wayleaf is a Rails 8.1 app with Postgres, Tailwind and Hotwire. Run every command from the repo root. The helpers are in `.claude/skills/verify-wayleaf/scripts/`, and `env.sh` defines everything they share: port `3101`, database `wayleaf_verify_<port>`, scratch folder `tmp/verify/<port>/` (`VERIFY_DIR`), and evidence folder `tmp/verify-evidence/`. Override the port with `VERIFY_PORT`, the database with `VERIFY_DB` and the scratch folder with `VERIFY_DIR`. An override counts only when it names the port: `VERIFY_DB` must end in `_<port>` and `VERIFY_DIR` in `/<port>`, and any other value falls back to the default. So a shell that sourced `env.sh` for one port can run a script on another port without picking up the first port's database or folder. Because the database and scratch folder follow the port, checkers in one checkout that pick different ports never share a server, pid file or database.

## Isolate

- The user's own server uses port 3000 and the databases `wayleaf_development` and `wayleaf_test`. `env.sh` refuses all three, so every script refuses them too.
- Before any `bin/rails` command against the verify instance, such as `db:migrate` or `runner`, run `source .claude/skills/verify-wayleaf/scripts/env.sh`. Without it, Rails connects to `wayleaf_development`.
- Do not edit `.env`. Do not touch `tmp/trial/` or evidence from other runs.
- Kill only the pid in `$VERIFY_DIR/server.pid`, never a process by name. `cleanup.sh` stops and deletes only what its own `VERIFY_DIR` and `VERIFY_DB` hold.
- Do not use `bin/dev`. It runs foreman with a Tailwind watcher, so there is no single pid to own and stop. `launch.sh` builds Tailwind once instead.

## Launch

```
.claude/skills/verify-wayleaf/scripts/launch.sh
```

From nothing, it creates the database, loads the schema, runs `db/seeds.rb`, builds Tailwind, and starts the server. It waits until `doctor.sh` passes, then prints `READY`. If the server dies or never gets healthy, it prints the doctor output and the end of `$VERIFY_DIR/server.log`.

It sets `WAYLEAF_FAKE_GOOGLE=true` unless the environment already sets it, so sign-in works in a worktree with no `.env`. It needs local Postgres running and `bundle install` done. Features that call AI providers read `ANTHROPIC_API_KEY` and `GEMINI_API_KEY` from `.env`. None needs them today.

## Doctor

```
.claude/skills/verify-wayleaf/scripts/doctor.sh
```

Read-only. Exit 0 means the instance is ours and worth driving. Run it whenever something looks off, and again before you write up a result.

## Drive

Read [features/README.md](features/README.md) and the matching feature file first. Then use the lightest tool that exercises the real user path:

- For status codes and headers, run `scripts/http.sh <path> <evidence-subdir>`.
- For rendered pages, run `scripts/browse.sh <path> <evidence-subdir> [css-selector-to-wait-for]`. It opens headless Chrome through Capybara (the `capybara` and `selenium-webdriver` gems are in the Gemfile `development` group with `require: false`, and `bundle exec` loads them) and saves `page.png`, `page.txt` and `meta.txt`. On a new machine, selenium-manager downloads chromedriver once, which needs network access.
- Wayleaf has no system specs (`Wayleaf/NoSystemSpecs`), so browser-only behaviour is checked here.
- To hold, release, abort or fail requests, or to go offline, use `scripts/slow_network.rb` (see the concurrency checklist). To get a signed-in grown-up with Peter Pan and a reading group on any database, use `scripts/library_setup.rb`.
- Before handing a PR over, run `bin/verify-all`. It launches a fresh instance on its own port (`3150` unless `VERIFY_PORT` says otherwise) and database, refuses to start if that port or its pid is already in use, runs every feature script that needs no second server in order, prints `VERIFY-ALL PASS` or which script failed, and cleans up on exit even when the launch fails.
- For clicks and forms, write a script next to `browse.rb` that reuses its Capybara session. Find elements by label, link text, id or `data-*` attribute, never by position. Link a reused script from its feature file.

## Checklists

Run the matching checklist for any change that writes data or changes a layout:

- [checklists/concurrency.md](checklists/concurrency.md): double submit, two tabs, two holders of one book, overlapping autosaves, slow network, failed saves.
- [checklists/narrow-widths.md](checklists/narrow-widths.md): no horizontal scroll at 375, 768, 1024 and 1280 px, long names, empty states.

When you add or change a checklist item, prove it with the `eval-checklist` skill and add or extend its case in `evals/checklists/`.

## Before handoff (builder)

The builder runs every matching checklist itself before handing a PR to the verifier (see `docs/review-loop.md`). For each item it writes or reuses a probe that exercises the item as written; "the scripts I already had pass" does not count. It writes one line per item to `tmp/verify-evidence/<pr>/checklist-<name>.md`:

```
- <item>: pass | fail | not applicable (<reason>) — <evidence path>
```

The blind verifier is still the final gate. It spot-checks these lines and spends its own effort on what they leave out.

## Evidence

Save everything under `tmp/verify-evidence/<feature-id>/`. Git ignores it, and cleanup keeps it. A proof shows:

- the action and the state that followed, not only the final screen, with before and after for anything that changes data;
- side effects next to what is visible, such as `psql "$DATABASE_URL" -c '<query>'` output and the relevant lines of `$VERIFY_DIR/server.log`. Copy log lines into the evidence folder before cleanup, because cleanup deletes `$VERIFY_DIR`;
- the real user path through routes and the browser, not `rails runner` setters or test-only endpoints. Mock only at a boundary that already isolates an outside system, such as the AI providers.

## Cleanup

```
.claude/skills/verify-wayleaf/scripts/cleanup.sh
```

Run it after every attempt, failed ones included. Set `KEEP_DB=1` to keep the database.

## Maintaining

When a route, page or job lands, add or update its file in `features/` in the same change. A run that drives one entry point while the map lists others is incomplete.
