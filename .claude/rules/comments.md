# Comments

**No comments in code.** Names, small methods and tests carry the meaning instead. A comment is allowed only as an exception, and it must start with `# exception:` followed by the reason:

```ruby
# exception: Google rejects any scope string other than this exact one
scope: "email,profile"
```

A bare `# exception:` with no reason still fails. Enforced by `Wayleaf/NoComments` in Ruby files. RuboCop does not read HAML, YAML or JavaScript, so in those files the rule is followed by hand for now.
