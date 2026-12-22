# Review loop

Every finding from a PR should make the next PR less likely to have the same kind of bug. [review-log.md](review-log.md) holds the findings. This page says what to do with them.

1. **Retro after every PR.** Once the PR is merged or handed over, go through all its findings in a short, blameless retro. Ask what let each one through, not who missed it.
2. **Label each finding** with a defect type (race, layout, error mapping, style and so on) and a trigger (builder tests, verifier, code-review or user), and add a row to the log.
3. **Give each recurring type the strongest home that fits**, in this order:
   - a cop or spec helper, when the lesson has no exceptions (`Wayleaf/NoComments`, `concurrently`);
   - a path-scoped rule in `.claude/rules/`, when it needs judgement;
   - a verifier checklist item in `.claude/skills/verify-wayleaf/checklists/`, when it needs a way of testing;
   - otherwise a one-off fix, with its spec.
4. **Rule changes ride in the fix PR.** The user reads and approves them there, as part of the change that taught the lesson.
5. **`/code-review high` runs before a PR is handed to the user.** Its findings go in the log like any other.
6. **Prune.** A rule that never fires, or keeps needing `# exception:`, is removed or reworded. Keep each rule file well under 200 lines.

The log's "Home" column is the check: a row that says "none yet" is the backlog for the next retro.
