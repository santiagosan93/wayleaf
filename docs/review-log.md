# Review log

One row per finding from a PR's review or verification. Defect types repeat on purpose: when a type shows up a second time, give it a stronger home (see [review-loop.md](review-loop.md)).

Trigger is what surfaced it: builder tests, verifier, code-review or user. Home is where the lesson now lives: cop, spec helper, rule, checklist or one-off.

| PR | Finding | Defect type | Trigger | Home | Commit |
|---|---|---|---|---|---|
| 2 (#10) | Two holders approving the same book's chapters at once | race | builder tests | spec (one-off), now also the concurrency checklist | [37d4ee8](https://github.com/santiagosan93/wayleaf/commit/37d4ee8) (`with_lock`) |
| 2 (#10) | The same grown-up adding a book twice at once | race | builder tests | one-off, now also the concurrency checklist | [0b4a2ae](https://github.com/santiagosan93/wayleaf/commit/0b4a2ae) (`find_or_create_by!`, rescue falls back to `find_by!`) |
| 2 (#10) | The upload button could be double-submitted | UX race | verifier | one-off (`submit_once_controller`), now also the concurrency checklist | [b2750ff](https://github.com/santiagosan93/wayleaf/commit/b2750ff) |
| 2 (#10) | A flaky JS system spec | test cost | builder tests | cop (`Wayleaf/NoSystemSpecs`) and rule in `tests.md` | [0d4aad9](https://github.com/santiagosan93/wayleaf/commit/0d4aad9) |
| 2 (#10) | Code comments in code | style | user | cop (`Wayleaf/NoComments`) and `comments.md` | [95e232c](https://github.com/santiagosan93/wayleaf/commit/95e232c) |
| 2 (#10) | `tap` used to build objects | style | user | cop (`Wayleaf/AvoidTap`) and `ruby.md` | [f3ff072](https://github.com/santiagosan93/wayleaf/commit/f3ff072) |
| 2 (#10) | No blank lines around multi-line blocks | style | user | cop (`Wayleaf/EmptyLinesAroundMultilineBlock`) and `ruby.md` | [4928116](https://github.com/santiagosan93/wayleaf/commit/4928116) |
| 2 (#10) | One private controller method per action, doing more than params | design | user | rule in `controllers.md` | [e34cf5c](https://github.com/santiagosan93/wayleaf/commit/e34cf5c) |
| 2 (#10) | Partials and full views both took locals | design | user | rule in `views.md` | [1296e16](https://github.com/santiagosan93/wayleaf/commit/1296e16) |
| 2 (#10) | `querySelector` and `addEventListener` in Stimulus controllers | design | user | rule in `stimulus.md` | [0834e9a](https://github.com/santiagosan93/wayleaf/commit/0834e9a) |
| 3 (#11) | Sideways overflow below 1024px | layout | verifier | checklist (`narrow-widths.md`) and layout script | [3eff37e](https://github.com/santiagosan93/wayleaf/commit/3eff37e) |
| 3 (#11) | Scroll jumped to the top after a tick | UX | verifier | layout script, `tick-keeps-scroll` feature, and the checklist | [3eff37e](https://github.com/santiagosan93/wayleaf/commit/3eff37e) |
| 3 (#11) | Long group names overflowed | layout | verifier | checklist (`narrow-widths.md`, long names) | [3eff37e](https://github.com/santiagosan93/wayleaf/commit/3eff37e) |
| 3 (#11) | Error wording was not plain | copy | verifier | one-off (request spec) | [3eff37e](https://github.com/santiagosan93/wayleaf/commit/3eff37e) |
| 3 (#11) | Sections were not in the fixed order | logic | verifier | one-off (model and request specs) | [3eff37e](https://github.com/santiagosan93/wayleaf/commit/3eff37e) |
| 3 (#11) | `before_action` split across the controller | style | verifier | one-off | [3eff37e](https://github.com/santiagosan93/wayleaf/commit/3eff37e) |
| 3 (#11) | Autosave sent the whole `sections[]` set, so two quick ticks raced and the last write won | race | code-review | spec helper (`concurrently`), rules in `controllers.md`, `stimulus.md`, `tests.md`, and the concurrency checklist | [3bb5c41](https://github.com/santiagosan93/wayleaf/commit/3bb5c41), [9e1617e](https://github.com/santiagosan93/wayleaf/commit/9e1617e) |
| 4 (#12) | F1: `perform_now` plus `retry_on` swallowed errors | job and retry | verifier | one-off (job specs) | [131334a](https://github.com/santiagosan93/wayleaf/commit/131334a) |
| 4 (#12) | N1: Anthropic errors were not mapped to `Ai::Error` | error mapping | verifier | one-off (adapter specs) | [131334a](https://github.com/santiagosan93/wayleaf/commit/131334a) |
| 4 (#12) | N2: refused chapters had no final state | state | verifier | one-off (`analysis_refused_at`) | [131334a](https://github.com/santiagosan93/wayleaf/commit/131334a) |
| 4 (#12) | N3: Gemini refusals were detected by safety reasons only | error mapping | verifier | one-off (adapter spec) | [131334a](https://github.com/santiagosan93/wayleaf/commit/131334a) |
| 4 (#12) | N5: a JPEG was stored with the wrong file type | data | verifier | one-off (job spec) | [131334a](https://github.com/santiagosan93/wayleaf/commit/131334a) |
| 4 (#12) | N6: AI config was not validated at boot | config | verifier | one-off (`Ai::Config`, initializer) | [131334a](https://github.com/santiagosan93/wayleaf/commit/131334a) |
| 4 (#12) | Open: a 600s SDK timeout can block a worker | job and retry | verifier (re-verify) | none yet | still open |
| 4 (#12) | Open: quote the ERB in `config/ai.yml` | config | verifier (re-verify) | none yet | still open |
