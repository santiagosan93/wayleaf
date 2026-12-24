# Queries checklist

Run this for any change to what a page, job or live update loads. It looks for N+1 queries: one more query for every book, chapter or picture shown.

## Check each

- **The page has a spec.** Every page that shows a list has an example in `spec/requests/page_queries_spec.rb`, and that example adds more of every kind of record the page repeats, images included. A page or list without one is a finding.
- **The spec can fail.** Take out the preload the page relies on (`eager_load`, `includes`, `with_attached_*`) and run the example. If it still passes, it isn't testing the list. Put the preload back.
- **Jobs have a spec too.** Every job or live update that reads a list has an example in `spec/jobs/job_queries_spec.rb`. For a job that runs again while it waits, the example measures one waiting run.
- **Jobs.** Run the job for a small record and for one with several times more pictures, sections or chapters. Queries may grow only for records the job writes, never for ones it reads one at a time.
- **Live updates.** A broadcast sent to several reading groups must not run a query for each group, and one that redraws a single card must not load the whole pack once per card.
- **Repeats in the log.** Load the page with many records and read its lines in `$VERIFY_DIR/server.log`. The same `SELECT` with a different id several times in one request is a finding, `CACHE` lines included.

## Pass

- The query count of each page is the same for a few records and for many. Write both numbers for each page in the evidence folder.

## Gotchas

- Compare a few records with many, never none with many: an empty list skips its preloads.
- Load the page once before counting, because the first load can run extra queries.
