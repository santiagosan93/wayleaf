---
paths:
  - "**/*.rb"
---

# Ruby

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
