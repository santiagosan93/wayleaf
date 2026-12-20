---
name: verify-wayleaf
description: Launch Wayleaf (Rails 8 web app, Postgres) on an isolated port and database, check it is healthy, drive it in headless Chrome or curl like a user, and capture screenshots and HTTP transcripts as proof. Use whenever you need to confirm a Wayleaf change works in the real running app, not just in tests.
---

# Verify Wayleaf

Wayleaf is a Rails 8.1 app (Ruby 3.3.1, Postgres, Tailwind, Hotwire importmap). The surface is a web UI plus `GET /up`. Run everything from the repo root. All helpers are in `.claude/skills/verify-wayleaf/scripts/` and share `env.sh`.

Fixed names (override with env vars if needed): port `3101` (`VERIFY_PORT`), database `wayleaf_verify` (`VERIFY_DB`), URL `http://127.0.0.1:3101`, scratch `tmp/verify/`, evidence `tmp/verify-evidence/`.

## Isolate

- Never use port 3000 or database `wayleaf_development` / `wayleaf_test`: the user may be running their own server there. `launch.sh` refuses port 3000 and refuses a port someone else owns.
- The instance runs in `RAILS_ENV=development` with `DATABASE_URL=postgresql:///wayleaf_verify`, which overrides `config/database.yml` for that process only. `.env` is loaded by dotenv but never overrides these. Do not edit `.env`.
- Do not touch `tmp/trial/` or `tmp/verify-evidence/` of other runs. Only kill the pid in `tmp/verify/server.pid`, never by process name.
- `bin/dev` (foreman: server + tailwind watcher) is for humans and binds port 3000; do not use it. `launch.sh` runs `tailwindcss:build` once instead of the watcher.

## Launch

```
.claude/skills/verify-wayleaf/scripts/launch.sh
```

From nothing it creates `wayleaf_verify`, loads the schema, runs `db/seeds.rb` (currently empty), builds Tailwind, starts `bin/rails server -b 127.0.0.1 -p 3101`, and waits up to 60s until both `/up` and `/` return 200. Success prints `READY http://127.0.0.1:3101 pid=<pid> db=wayleaf_verify`. On failure it prints the log tail (`tmp/verify/server.log`).

Needs local Postgres running and `bundle install` done. When features need API keys (`ANTHROPIC_API_KEY`, `GEMINI_API_KEY` in `.env.example`), they come from `.env`; none is needed today.

## Doctor

```
.claude/skills/verify-wayleaf/scripts/doctor.sh
```

Read-only. Checks: our pid alive, port 3101 owned by that pid, `/up` 200, `/` 200, `wayleaf_verify` reachable, `tailwind.css` built. Exit 0 means worth driving. Run it first whenever anything looks off, and again before you write up a result.

## Drive

Pick the lightest harness that exercises the real user path:

- HTTP (health, status codes, headers): `.claude/skills/verify-wayleaf/scripts/http.sh <path> <evidence-subdir>`
- Browser (rendered pages, clicks, forms): `bundle exec ruby .claude/skills/verify-wayleaf/scripts/browse.rb <path> <evidence-subdir> [css-selector-to-wait-for]`. It uses `selenium-webdriver` from the Gemfile with headless Chrome (installed at /Applications); selenium-manager downloads chromedriver on first run (needs network once). It saves `page.png`, `page.txt`, `meta.txt` and prints the visible text.
- For multi-step flows (click, fill, submit) write a small Ruby script next to `browse.rb` using the same `Selenium::WebDriver` setup, and prefer ids, `data-*` attributes, labels and link text over positions. Keep the script under `scripts/` if it will be reused, and link it from the feature file.

What to drive is in [features/README.md](features/README.md). Read it and the matching feature file before driving. It lists what exists today and must be extended when a feature lands.

## Evidence

Everything goes under `tmp/verify-evidence/<subdir>/` (gitignored, survives cleanup). Use one subdir per feature and run, named like `<feature-id>` or `<feature-id>-<change>`. For a proof capture:

- the action and the resulting state, not only the final screen (HTTP transcript plus a screenshot; before and after for mutations);
- side effects next to what is visible: for example `psql -d wayleaf_verify -c '<query>'` output saved to a file, and relevant lines from `tmp/verify/server.log` (copy them into the evidence dir before cleanup, since cleanup deletes `tmp/verify/`);
- the real user path: through routes and the browser, not `rails runner` setters or test-only endpoints. Mocks only where a production boundary already isolates an external system (the AI providers, once they exist).
- state the app identity in the proof (URL and title are in `meta.txt`).

## Cleanup

```
.claude/skills/verify-wayleaf/scripts/cleanup.sh
```

Stops only the pids in `tmp/verify/*.pid` (TERM, then KILL if needed), drops `wayleaf_verify` (set `KEEP_DB=1` to keep it), removes `tmp/verify/`. It leaves `tmp/verify-evidence/` alone. Run it after every attempt, including failed ones. `app/assets/builds/tailwind.css` is a gitignored build output and is left in place.

## Maintaining

When a feature lands (a route, a job, a page), add or update its file in `features/` in the same change. A verification run that drives one entry point while the map lists others is incomplete.
