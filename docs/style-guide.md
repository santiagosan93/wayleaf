# Style guide

Wayleaf's house style on top of [rubocop-rails-omakase](https://github.com/rails/rubocop-rails-omakase). Every rule marked **enforced** fails `bin/rubocop`, and so fails CI, for anyone who breaks it. The custom cops live in [lib/rubocop/cop/wayleaf/](../lib/rubocop/cop/wayleaf/), each with a spec in `spec/lib/rubocop/cop/wayleaf/`.

## Comments

**No comments in code.** Names, small methods and tests carry the meaning instead. A comment is allowed only as an exception, and it must start with `# exception:` followed by the reason:

```ruby
# exception: Google rejects any scope string other than this exact one
scope: "email,profile"
```

A bare `# exception:` with no reason still fails. Enforced by `Wayleaf/NoComments` in Ruby files. RuboCop does not read HAML, YAML or JavaScript, so in those files the rule is followed by hand for now.

## No `tap`

Assign the object to a local variable and work on it. It reads top to bottom, and `tap` gains nothing in speed.

```ruby
grown_up = find_or_initialize_by(google_uid: auth.uid)
grown_up.update!(email: auth.info.email, name: auth.info.name)
grown_up
```

Enforced by `Wayleaf/AvoidTap`.

## A blank line around `private`

`private`, `protected` and `public` always have an empty line before and after them. Enforced by `Layout/EmptyLinesAroundAccessModifier`, and `bin/rubocop -a` fixes it.

## Environment variables

**Read them with `ENV.fetch("NAME", default)`, never `ENV["NAME"]`.** Pass the default the app should use when the variable is missing, or `nil` when there is none. Leave the default out only when the app must not start without the variable, so `ENV.fetch` raises. Setting a variable with `ENV["NAME"] ||= value` is allowed. Enforced by `Wayleaf/EnvFetch`.

**On/off switches use `"true"` and `"false"`, never `"1"` and `"0"`.** Compare against `"true"` and default to `"false"`:

```ruby
ENV.fetch("WAYLEAF_FAKE_GOOGLE", "false") == "true"
```

A block default (`ENV.fetch("NAME") { "1" }`) or an `||` fallback (`ENV["NAME"] || "1"`) counts as a default too. Numeric defaults are written as numbers, for example `ENV.fetch("WEB_CONCURRENCY", 1)`, not `"1"`.

Enforced by `Wayleaf/EnvBoolean`, which flags `"1"` or `"0"` as a default, a fallback or in a comparison with an environment variable.

## Views

Views are written in HAML, and generators produce HAML through `haml-rails`. Plain-text and JSON templates, such as the text mailer layout and the PWA manifest, stay ERB.

A full view, such as `chapters/index`, reads instance variables that the controller sets before it renders, including when another controller renders that view. Only partials take `locals`:

```ruby
@chapters = @book.chapters
render "chapters/index", status: :unprocessable_entity
```

```haml
= render "books/cover", book: book
```

## Stimulus controllers

A controller reaches the elements it works on through targets, never through `document.querySelector`, `querySelectorAll` or `getElementById`. A controller listens to events through actions declared in the view, including global ones such as `pageshow@window->submit-once#restore`, never through `addEventListener` or `removeEventListener`.

```haml
= form_with url: books_path, data: {controller: "submit-once", action: "submit->submit-once#disable pageshow@window->submit-once#restore"} do |form|
  = form.submit "Upload book", data: {submit_once_target: "button"}
```

## Controllers

**A controller only does HTTP work.** It finds the record, calls one model method or service, and maps the outcome to a response. Questions about the data, such as comparing records or deciding what happened, belong in the model, which returns an outcome (a symbol is fine) for the controller to map. Choosing the response wording stays in the controller.

```ruby
def create
  @book = Current.grown_up.books.find(params[:book_id])
  case @book.approve_chapters!(removing: removing, shown: shown)
  when :approved, :already_approved
    redirect_to root_path, notice: "#{@book.title} is in your library."
  when :nothing_left
    @chapters = @book.chapters
    render "chapters/index", status: :unprocessable_entity
  end
end
```

Controllers use only the standard actions. An action that doesn't fit becomes its own resource controller, like `resource :chapter_approval` or `resources :grown_up_books`.

Private controller methods are limited to reading params (strong parameters, one `*_params` method per action where possible, `params.expect` when the key is required) and response helpers such as a repeated flash text. A private method that serves one action is fine for that reason.

Checks on input that no model backs, such as an uploaded file, live in the service that receives the input and raise an error the controller rescues, not inline in the action.

## Tests

Tests are RSpec specs in `spec/`: model specs, request specs and system specs. A spec checks what a user or caller can observe, not how the code does it.
