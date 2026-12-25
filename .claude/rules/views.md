---
paths:
  - "app/views/**"
  - "app/controllers/**"
---

# Views

Views are written in HAML, and generators produce HAML through `haml-rails`. Plain-text and JSON templates, such as the text mailer layout and the PWA manifest, stay ERB.

**Every form or button that writes data locks on the first click.** Put `submit-once` on the form (`form: {data: ...}` for a `button_to`), with an action that calls `submit-once#disable` on `submit` or `turbo:submit-start`, and `submit_once_target: "button"` on its button. A link never writes data. A form that needs its own controller locks in a `submit` action too, and that controller joins `GUARDS` in `spec/support/unguarded_forms.rb` along with a browser check that clicks twice while the server holds the first request (see `upload.rb`). Searches, autosaves and forms inside `%noscript` are exempt. Enforced by `spec/lib/form_rules_spec.rb`.

A full view, such as `chapters/index`, reads instance variables that the controller sets before it renders, including when another controller renders that view. Only partials take `locals`:

```ruby
@chapters = @book.chapters
render "chapters/index", status: :unprocessable_entity
```

```haml
= render "books/cover", book: book
```
