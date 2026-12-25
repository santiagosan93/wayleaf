---
name: build
description: Build a change to Wayleaf in poteto mode, with the checklists run before any review. Use before writing or changing any code in this repo - a feature, a bug fix, a refactoring, or a fix for a review finding - including when the main session would write the code itself. Not for questions, investigations or docs-only edits.
---

# Build

Every change to Wayleaf's code goes through these steps.

1. **Ask for poteto mode.** Only the user can start it. If they haven't typed `/poteto-mode` in this session, stop before writing any code and ask them to type `/poteto-mode` followed by the task, giving them the line ready to paste. Reading code to understand the task first is fine. Continue without it only if they say so; the steps below still apply. A builder spawned by a session that already did this doesn't ask again.
2. **Give the code to a builder.** Spawn a fresh `pstack:poteto-agent`. Its prompt holds what poteto mode asks for, the goal, the files, the success criteria, and [brief.md](brief.md) copied in full with the PR number filled in. A brief without that text is not ready to send. A session that can't spawn agents is the builder itself and follows `brief.md`.
3. **Check the handoff yourself.** When the builder reports back, run `bin/ready-for-review <pr-number>`. If it prints `NOT READY FOR REVIEW`, the work goes back to the builder. Don't start a review and don't tell the user it is ready.
4. **Review.** Only now run `/code-review high`, and follow "When to stop" in [docs/review-loop.md](../../../docs/review-loop.md). A fix for a review finding is a build too: a fresh builder, the same brief, and the check again. Once the fix is in, add its row to `docs/review-log.md` yourself. Comments the user ignores are not logged.
5. **Hand over.** Run `bin/ready-for-review <pr-number>` once more on the final commit, mark the PR ready, and give the user its output with the evidence paths.

Where poteto mode and this repo's docs disagree, this repo wins.
