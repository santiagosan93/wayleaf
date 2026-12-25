# Wayleaf

Style rules live in `.claude/rules/` and load on their own when you work on matching files. `docs/style-guide.md` lists them. When you change a file with a shell command instead of the edit tools, read the matching rule file first, because path-scoped rules don't load for shell edits.

Before writing or changing any code, start the `build` skill. It asks the user to type `/poteto-mode` if they haven't, and puts the checklists in the builder's brief.

Whoever writes the code, this session included, is the builder in `docs/review-loop.md`. Open PRs as drafts. Before telling the user a PR is ready for review, run every matching checklist in `.claude/skills/verify-wayleaf/checklists/` and get `READY FOR REVIEW` from `bin/ready-for-review <pr-number>`.

Read `GLOSSARY.md` for the words the product uses. For what Wayleaf is and what each PR builds, read `docs/product.md` and `docs/plan.md`.

`docs/review-log.md` lists only the review comments and reported bugs that were fixed, to test the checklists against. Add a row only when the fix is in the code. Builders don't read it. `docs/review-loop.md` says how a finding becomes a rule, cop, helper or checklist item.
