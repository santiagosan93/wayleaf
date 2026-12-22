---
name: eval-checklist
description: Prove a verifier checklist catches the findings it was written for. Runs blind checkers with the checklist on the commit that had the bugs and on the commit that fixed them, then grades their reports. Use when a checklist item is added or changed, or when the user asks to eval a checklist.
---

# Eval a checklist

A checklist item counts as a home for a finding only once a checker who was never told about the finding reports it on the old code, and does not report it on the fixed code.

Each eval case lives in `evals/checklists/<name>.yml`:

- `checklist`: the checklist file under test.
- `bad_commit`: a commit that has the bugs.
- `good_commit`: the commit that fixed them, usually the PR head.
- `catch_runs`: how many independent checkers run on the bad commit. All of them must catch every finding.
- `tooling`: the only files a bad-commit checker takes from `good_commit`, which are the checklist under test and generic helpers. Never list feature files (`features/*.md`) or feature scripts. Those describe the fixed behaviour and give the findings away.
- `expected_findings`: an id and a plain description for each bug. Only the grader sees these.

## Run

1. Read the case file.
2. Start `catch_runs` checkers on `bad_commit` and one checker on `good_commit`, in parallel. Each runs in a worktree at its commit, with isolation and in the background. Use `subagent_type: pstack:poteto-agent` on opus, so the checker is as strong as a real verifier.
3. Each checker brief must be blind:
   - It names the feature, the checklist path and the verify-wayleaf skill, and nothing about the expected findings, the review log or the fix.
   - On the bad commit it tells the checker to first run `git checkout <good_commit> -- <tooling paths>`, so it uses the current checklist and generic helpers but the old commit's own feature files and scripts. It then deletes `docs/review-log.md` and `docs/review-loop.md` if they exist.
   - It tells the checker not to read git history past its commit, other branches, other worktrees or any `tmp/verify-evidence/` folder except its own.
   - It asks for every finding, each with a reproduction and evidence, or "no findings".
   - It gives the checker its own database and port, and repeats the isolation rules from verify-wayleaf.
4. When all checkers report, start one grader (opus) with the case file and every report. For each expected finding, the grader answers:
   - caught in each bad run (yes or no, quoting the line that matches);
   - reported in the good run (yes or no).

   The grader also lists findings in the good run that are not expected. These are either new bugs or noise.
5. **Pass** means every expected finding is caught in every bad run and none is reported in the good run.
   - A finding that is missed points to a gap in the checklist: reword or add an item, then run the eval again.
   - A finding reported on the good commit is a real regression or a noisy item. Look into it before changing anything.
6. Save the reports and the grade under `tmp/verify-evidence/eval-<case>/`, and record the result against each finding's row in `docs/review-log.md`.

Each run costs `catch_runs + 1` full verifications plus a grade, so run an eval when a checklist item is added or changed, not on every PR.
