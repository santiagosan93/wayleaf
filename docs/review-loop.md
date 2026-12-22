# Review loop

Every finding from a PR should make the next PR less likely to have the same kind of bug. [review-log.md](review-log.md) holds the findings. This page says what to do with them.

1. **Retro after every PR.** Once the PR is merged or handed over, go through all its findings in a short, blameless retro. Ask what let each one through, not who missed it.
2. **Label each finding** with a defect type (race, layout, error mapping, style and so on) and a trigger (builder tests, verifier, code-review or user), and add a row to the log.
3. **Give each recurring type the strongest home that fits**, in this order:
   - a cop or spec helper, when the lesson has no exceptions (`Wayleaf/NoComments`, `concurrently`);
   - a path-scoped rule in `.claude/rules/`, when it needs judgement;
   - a verifier checklist item in `.claude/skills/verify-wayleaf/checklists/`, when it needs a way of testing;
   - otherwise a one-off fix, with its spec.
4. **Prove the home would have caught it.** A home counts only once it fails on the bug. Either revert the fix and show the new spec, cop or script fails (a mutation), or replay the original reproduction against the commit that had the bug and show it fails there and passes on the fix. Save the output in the evidence folder and link it from the log row. A spec that still passes with the fix removed is not a home yet. A checklist item is proved by the `eval-checklist` skill instead: blind checkers using the checklist must report the finding on the commit that had the bug and not on the fix (cases in `evals/checklists/`).
5. **Rule changes ride in the fix PR.** The user reads and approves them there, as part of the change that taught the lesson.
6. **`/code-review high` and `bin/verify-all` run before a PR is handed to the user.** `bin/verify-all` runs every feature script in order on a fresh instance and must print `VERIFY-ALL PASS`. Findings from either go in the log like any other.
7. **Prune.** A rule that never fires, or keeps needing `# exception:`, is removed or reworded. Keep each rule file well under 200 lines.

The log's "Home" column is the check: a row that says "none yet" is the backlog for the next retro.
