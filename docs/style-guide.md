# Style guide

Wayleaf's house style on top of [rubocop-rails-omakase](https://github.com/rails/rubocop-rails-omakase). Every rule marked **enforced** fails `bin/rubocop`, and so fails CI, for anyone who breaks it. The custom cops live in [lib/rubocop/cop/wayleaf/](../lib/rubocop/cop/wayleaf/), each with a spec in `spec/lib/rubocop/cop/wayleaf/`.

The rules live in [.claude/rules/](../.claude/rules/), one file per topic. Claude Code loads each file only when it works on the files that the rule's `paths` list names. A file with no `paths` loads in every session.

| Rule | Applies to |
|---|---|
| [Comments](../.claude/rules/comments.md) | every file |
| [Ruby](../.claude/rules/ruby.md): no `tap`, a blank line around `private` and multi-line blocks, no `{ }` block inside a `{ }` block, environment variables | `**/*.rb` |
| [Models and services](../.claude/rules/models.md): check and write under a lock, undo the mark when a job can't be queued | `app/models/`, `app/services/` |
| [Controllers](../.claude/rules/controllers.md) | `app/controllers/` |
| [Views](../.claude/rules/views.md): HAML, instance variables for full views, locals for partials | `app/views/`, `app/controllers/` |
| [Stimulus controllers](../.claude/rules/stimulus.md) | `app/javascript/`, `app/views/` |
| [Tests](../.claude/rules/tests.md): no system specs, browser checks go through `verify-wayleaf` | `spec/` |

To add a rule, put it in the matching file, or in a new file with a `paths` list, and add a row here.
