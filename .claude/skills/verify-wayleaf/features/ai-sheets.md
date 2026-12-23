# AI chapter analysis and reference sheets

Jobs only, no route. `EnsureChapterSheetsJob.perform_now(chapter_id, age_range)` analyses the chapter and every earlier one, then draws a reference sheet for each subject's current look. Both steps make only what is missing.

## Driving it

- Costs money. Keep `ANTHROPIC_API_KEY` and `GEMINI_API_KEY` in `.env` and never print them. Check with `bin/rails runner 'puts ENV.fetch("GEMINI_API_KEY", "").present?'`.
- Launch with `WAYLEAF_FAKE_GOOGLE=true`, then `scripts/add_peter_pan.sh <evidence-subdir>` to upload and approve Gutenberg's *Peter Pan* (copy it into `tmp/books/` first).
- Run `AI_RUN_OUT=<absolute evidence dir> AI_RUN_CAP=3.0 AI_RUN_CHAPTER=2 scripts/ai_chapter_run.sh`. It wraps the real adapters in a budget guard that stops before a call that could pass the cap, runs the job twice, and writes `calls.jsonl` (usage and dollars per call), `summary.json` and the sheet images.
- Pass if `summary.json` shows the second run with 0 calls, `subjects_without_finished_sheet` empty and `sheets_for_later_subjects` empty.

## Gotchas

- Rates are constants at the top of `ai_chapter_run.rb`. Update them when prices change.
- Images use the inline job adapter, one at a time, so wall time is the sum of the calls.
