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

## A blank line around multi-line blocks

A multi-line `do ... end` block has an empty line before it and after its `end`, like `private`. No empty line is needed when the block is the first or last statement of its body, and a comment directly above the block counts as part of it. One-line blocks and `{ }` blocks are not affected.

```ruby
chapters.where(id: removing).delete_all

kept.each.with_index(1) do |chapter, position|
  chapter.update!(position: position) unless chapter.position == position
end

update!(chapters_approved_at: Time.current)
```

Enforced by `Wayleaf/EmptyLinesAroundMultilineBlock`, and `bin/rubocop -a` fixes it.

## No `{ }` block inside a `{ }` block

A one-line block nested in another reads inside out. Name what the inner block builds in a small private method, then compare the collections. Set difference reads well for "is everything here?" checks:

```ruby
def sections_finished?(keys)
  (keys - finished_section_keys).empty?
end

private

  def finished_section_keys
    pack_sections.select(&:finished?).map(&:key)
  end
```

Symbol shorthand (`map(&:title)`) and lambdas (`-> { }`) inside a block are fine. When the inner block really belongs inside, write the outer one as `do ... end`. Enforced by `Wayleaf/NoNestedBraceBlocks`.

## Environment variables

**Read them with `ENV.fetch("NAME", default)`, never `ENV["NAME"]`.** Pass the default the app should use when the variable is missing, or `nil` when there is none. Leave the default out only when the app must not start without the variable, so `ENV.fetch` raises. Setting a variable with `ENV["NAME"] ||= value` is allowed. Enforced by `Wayleaf/EnvFetch`.

**On/off switches use `"true"` and `"false"`, never `"1"` and `"0"`.** Compare against `"true"` and default to `"false"`:

```ruby
ENV.fetch("WAYLEAF_FAKE_GOOGLE", "false") == "true"
```

A block default (`ENV.fetch("NAME") { "1" }`) or an `||` fallback (`ENV["NAME"] || "1"`) counts as a default too. Numeric defaults are written as numbers, for example `ENV.fetch("WEB_CONCURRENCY", 1)`, not `"1"`.

Enforced by `Wayleaf/EnvBoolean`, which flags `"1"` or `"0"` as a default, a fallback or in a comparison with an environment variable.
