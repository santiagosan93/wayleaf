## Before you hand this off

You are the builder in `docs/review-loop.md`. Your work is not finished until the checklists have run on your last commit.

1. Read `CLAUDE.md`, the rules in `.claude/rules/` that match your files, and the checklists in `.claude/skills/verify-wayleaf/checklists/`, so you build with them in mind. Don't read or edit `docs/review-log.md`.
2. Once the change works and its specs pass, run `/simplify` on your diff, before any checklist, because it changes code. Skip files a generator produced unchanged. Run the specs again, and say in your report what it changed, or that it changed nothing. After a review fix, run it on that fix.
3. Commit, push, and open PR <pr-number> as a draft. If it doesn't exist yet, open it and use its number below.
4. Run every checklist in `.claude/skills/verify-wayleaf/checklists/` against the running app, using the `verify-wayleaf` skill. For each item, write or reuse a probe that does what the item says. Existing scripts passing does not count.
5. Record each checklist in `tmp/verify-evidence/pr<pr-number>/checklist-<name>.md`. Start the file with `Commit: <sha>`. Write one line per item: `- <item name>: pass, <evidence path>`, or `- <item name>: not applicable (<reason>)`. Record a failure as a failure, fix it, and run the item again.
6. Run `bin/verify-all` and save its output, with the same `Commit:` line, as `verify-all.txt` in that folder.
7. Run `bin/ready-for-review <pr-number>`. If it prints `NOT READY FOR REVIEW`, fix what it lists and run it again. Any later change to the code means running the affected items again and updating the records.

End your report with the exact output of `bin/ready-for-review`. Report anything you could not run. Never edit a record to say an item passed when it did not run.
