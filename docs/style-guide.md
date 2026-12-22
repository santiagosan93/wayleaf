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

## Stimulus controllers

A controller reaches the elements it works on through targets, never through `document.querySelector`, `querySelectorAll` or `getElementById`. A controller listens to events through actions declared in the view, including global ones such as `pageshow@window->submit-once#restore`, never through `addEventListener` or `removeEventListener`.

```haml
= form_with url: books_path, data: {controller: "submit-once", action: "submit->submit-once#disable pageshow@window->submit-once#restore"} do |form|
  = form.submit "Upload book", data: {submit_once_target: "button"}
```

## Tests

Tests are RSpec specs in `spec/`: model specs, request specs and system specs. A spec checks what a user or caller can observe, not how the code does it.
