---
name: build
description: Build a change to Wayleaf in poteto mode, with the checklists run before any review. Use before writing or changing any code in this repo - a feature, a bug fix, a refactoring, or a fix for a review finding - including when the main session would write the code itself. Not for questions, investigations or docs-only edits.
---

# Build

Every change to Wayleaf's code goes through these steps, whether or not the user typed `/poteto-mode`.

1. **Load poteto mode.** `poteto-mode` can't be started with the Skill tool, so read its files. Find the newest installed copy:

   ```sh
   ls -d ~/.claude/plugins/cache/cursor-plugins/pstack/*/skills/poteto-mode | sort -V | tail -1
   ```

   Read `SKILL.md` there in full, then the playbook in `playbooks/` that matches the task (`feature.md`, `bug-fix.md`, `refactoring.md`), and follow it. If the user already typed `/poteto-mode`, it is loaded: go to step 2. If no copy is installed, tell the user and stop.
2. **Give the code to a builder.** Spawn a fresh `pstack:poteto-agent`. Its prompt holds the goal, the files, the success criteria, the absolute path of poteto mode's `SKILL.md`, and [brief.md](brief.md) copied in full with the PR number filled in. A brief without that text is not ready to send. A session that can't spawn agents is the builder itself and follows `brief.md`.
3. **Check the handoff yourself.** When the builder reports back, run `bin/ready-for-review <pr-number>`. If it prints `NOT READY FOR REVIEW`, the work goes back to the builder. Don't start a review and don't tell the user it is ready.
4. **Review.** Only now run `/code-review high`, and follow "When to stop" in [docs/review-loop.md](../../../docs/review-loop.md). A fix for a review finding is a build too: a fresh builder, the same brief, and the check again.
5. **Hand over.** Run `bin/ready-for-review <pr-number>` once more on the final commit, mark the PR ready, and give the user its output with the evidence paths.

Where poteto mode and this repo's docs disagree, this repo wins.
