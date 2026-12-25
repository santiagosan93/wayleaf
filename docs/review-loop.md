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
6. **The builder runs every matching checklist before handing off.** The builder is whoever wrote the code: a build agent, or the main session when it writes the code itself. For a change that writes data, changes a layout or changes what is loaded, that is `concurrency.md`, `narrow-widths.md` or `queries.md` in `.claude/skills/verify-wayleaf/checklists/`. For each item the builder writes or reuses a probe that exercises the item as written. "The scripts I already had pass" does not count. It records one line per item in `tmp/verify-evidence/pr<number>/checklist-<name>.md`: pass, fail, or "not applicable" with the reason, plus the evidence path. The file starts with `Commit: <sha>`, the code it ran on. After any later change to the code, review fixes included, the items it touches run again. The verifier still runs blind and is the final gate: it spot-checks the builder's evidence and spends its own effort on what is left.
7. **`/code-review high` and `bin/verify-all` run before a PR is handed to the user.** `bin/verify-all` runs every feature script in order on a fresh instance and must print `VERIFY-ALL PASS`. Findings from either go in the log like any other.
8. **`bin/ready-for-review <pr-number>` decides when a PR is ready.** The PR stays a draft until it prints `READY FOR REVIEW`. It fails when a checklist is missing, skips an item, has a fail, or ran on older code, and when a `bin/verify-all` script has no pass in `verify-all.txt`. PR #19 was called ready with no checklist run, and a double submit reached the owner.
9. **Prune.** A rule that never fires, or keeps needing `# exception:`, is removed or reworded. Keep each rule file well under 200 lines.

The log's "Home" column is the check: a row that says "none yet" is the backlog for the next retro. A `dropped` row is not.

## Severity

- **High:** wrong data is saved, or the grown-up sees an error page.
- **Medium:** an action fails without saying so, or typed input is lost.
- **Low:** cosmetic, or it needs an unusual sequence such as several tabs, a held request or millisecond timing.

Judge a finding by how likely a normal grown-up is to hit it, not only by whether it can happen. A finding that needs a far-fetched sequence and loses no data is low, however correct it is. A visible problem in ordinary use, such as a title clipped on a phone, is worth fixing.

## When to stop

1. The `build` skill starts the work in poteto mode and gives the builder its brief. The builder builds, runs `/simplify` on its diff, opens a draft PR, runs every checklist and `bin/verify-all`, and gets `READY FOR REVIEW` from `bin/ready-for-review`. No review starts before that. Its self-check gets a row in the "Rounds" table of [review-log.md](review-log.md).
2. `/code-review high` runs on the head. The lead checks each finding against the code and gives it a severity from the scale above. Every finding gets a row in the log.
3. Only high findings go back, to a fresh builder. Medium and low findings become inline PR review comments, which the owner drops or asks to have implemented (see "Dropped findings").
4. Repeat steps 2 and 3 while a review finds a high, with **at most three reviews per PR**. After the third review, stop. Any high still open goes to the owner as a PR comment marked high, not into another round. Three reviews is where a human steps in: the owner looks at what kept coming back and decides whether it needs a new checklist item, rule or cop (see the homes above) rather than another fix.
5. The PR goes to the owner when a review finds no high, or after the third review.

The lead never starts a round for medium or low findings on its own judgment. A blind checker runs only when the owner asks for one. Checklist evals (`eval-checklist`) are not part of this loop. They run as a separate batch, for example overnight.

### Dropped findings

When the owner decides not to fix a finding, the lead sets its row in the log to `dropped`, with the reason in the Home column. Only the owner drops a finding.

Before posting a review's findings, the lead compares them with the dropped rows. A finding that matches one is not posted again, unless something changed that makes it likelier or worse. Then the comment says what changed.

### Why there is a cap

The cap exists because rounds feed themselves. PR 3 ran six rounds over about four hours, chasing ever-rarer bugs. In PR 5, the fix for one round's high caused the next round's high.

### PR comment format

Every medium and low finding, and any high left open at the cap, is posted in this format. Write each comment for someone who did not watch the review run:

- a bold title saying what the grown-up experiences;
- **Background:** what this code does in the product, in plain words;
- **What goes wrong:** the numbered steps a grown-up takes to hit the bug, as a reproduction the reviewer can follow in their head or in the app. This part is required: it is what lets the reviewer connect the file to the product;
- **Why it happens:** the cause, briefly, naming the file and method;
- **How bad:** the severity and why;
- **Suggested fix.**

Example:

> **A second group's "Make pack" click does nothing when another group is already making that chapter**
>
> **Background:** groups with the same age range share one pack per chapter. Each group chooses its own activity sections, and "Make pack" makes whatever that group's sections still need.
>
> **What goes wrong:**
> 1. A grown-up has two 4 to 5 groups on *Peter Pan*. "Bedtime" has only "Before reading" ticked, and "Saturdays" has all six sections.
> 2. They click "Make pack" on chapter 1 for Bedtime. The spinner starts.
> 3. While it spins, they open Saturdays and click "Make pack" on chapter 1. It shows the spinner too.
> 4. Bedtime's pack finishes. Saturdays' row turns back into a "Make pack" button, and its other five sections were never made.
>
> **Why it happens:** `Packs::Request` returns `:making` without queuing a job whenever the shared pack is being worked on, but the running job only makes the first group's sections.
>
> **How bad:** medium. The click fails without saying so, and no data is wrong.
>
> **Suggested fix:** queue a job for this group's sections anyway (the job makes only what's missing), or have the running job pick up every requested section.
