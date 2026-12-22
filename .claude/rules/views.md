---
paths:
  - "app/views/**"
  - "app/controllers/**"
---

# Views

Views are written in HAML, and generators produce HAML through `haml-rails`. Plain-text and JSON templates, such as the text mailer layout and the PWA manifest, stay ERB.

A full view, such as `chapters/index`, reads instance variables that the controller sets before it renders, including when another controller renders that view. Only partials take `locals`:

```ruby
@chapters = @book.chapters
render "chapters/index", status: :unprocessable_entity
```

```haml
= render "books/cover", book: book
```
