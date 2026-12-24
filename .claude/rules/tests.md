---
paths:
  - "spec/**"
---

# Tests

Tests are RSpec specs in `spec/`: model specs, request specs, service specs and cop specs. A spec checks what a user or caller can observe, not how the code does it.

System specs are banned: no `spec/system/`, no `type: :system`, no Capybara or browser driver in `spec/`. Browser specs are slow and cost money on GitHub CI. Cover server behaviour with a request spec that checks the status, redirect, flash, database state or rendered HTML. Anything that only exists in the browser (Stimulus controllers, CSS states, back-button behaviour) is checked live by an agent through the `verify-wayleaf` skill, and its feature file in `.claude/skills/verify-wayleaf/features/` says how.

Enforced by `Wayleaf/NoSystemSpecs`.

Any write that two people or two tabs can send at once gets a spec tagged `:concurrent`, which fires the writes through `concurrently` from `spec/support/concurrently.rb`. Use a request spec when the race goes through a controller. Specs start threads only through `concurrently`, enforced by `spec/lib/spec_rules_spec.rb`. Every request that loads a record that can be removed, pages and lists such as the library included, and every write under a removable parent, joins the `"a request racing a removal"` shared example from `spec/support/removal_races.rb` (see `spec/requests/reading_groups_racing_removals_spec.rb` and `spec/requests/books_racing_removals_spec.rb`). It races the request against removing the record and its parent, at the same moment and just after each read of the record's table, and fails on any 404 or 5xx from either side. A record and the parent it shows load in one query (`eager_load`), because a second query can find the parent gone.

Whether a write needs a race spec at all is judged in review and by the concurrency checklist, because no check can tell.

`:concurrent` specs commit for real and truncate every table afterwards. That assumes one test database per run: never run them in parallel against a shared database.

Every page that shows a list has an example in `spec/requests/page_queries_spec.rb`. `expect_no_extra_queries(path)`, from `spec/support/query_counts.rb`, loads the page, adds more records in its block, and fails if the page then runs more queries. Add records of every kind the page repeats, with their images. A new list on an existing page needs its records added to that page's example. Every job or live update that reads a list has an example in `spec/jobs/job_queries_spec.rb`, which does the same with `expect_same_queries`. See the queries checklist for what the specs can't see.
