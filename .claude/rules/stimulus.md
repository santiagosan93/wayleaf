---
paths:
  - "app/javascript/**"
  - "app/views/**"
---

# Stimulus controllers

A controller reaches the elements it works on through targets, never through `document.querySelector`, `querySelectorAll` or `getElementById`. A controller listens to events through actions declared in the view, including global ones such as `pageshow@window->submit-once#restore`, never through `addEventListener` or `removeEventListener`.

```haml
= form_with url: book_chapter_approval_path(@book), data: {controller: "submit-once", action: "submit->submit-once#disable pageshow@window->submit-once#restore"} do |form|
  = form.submit "Approve chapter list", data: {submit_once_target: "button"}
```

An autosave never goes through Turbo form submits. Turbo Drive keeps one form submission at a time and cancels the one in flight when another form is submitted or a link is followed, so overlapping autosave forms lose saves. A list of autosaved controls gets one controller that sends its own `fetch` requests through one queue: one request in flight, the latest wanted state per control, sent in order (see `section_autosave_controller.js`). It always sends the last click, even when it matches what the page last saved, because another tab may have changed the server since the page opened. When a save fails it puts the unsaved controls back to their last saved state and shows a short message in a target. A save answered with a redirect (the record is gone, or the session ended) is not a failure to retry: the controller reloads the page through Turbo, and the page the server sends explains what happened. The view keeps a button inside `%noscript` that saves the form without JavaScript.

Every write that goes through Turbo, a `button_to` included, reports a failure the same way, through the layout. The `write-failure` controller on `<body>` hears every `turbo:submit-end`. When no answer came (offline) or the answer was a 5xx, it shows "That didn't go through. Check your connection and try again." A 4xx explains itself: the server answers with the form and its errors, or, for a stale form token, a turbo-stream that keeps the page, refreshes every token and puts the reason in `#flash` (`ApplicationController#page_open_too_long`). A Turbo form also uses `submit-once` with `turbo:submit-end->submit-once#fail`, so the button and its label come back and what was typed stays. A `button_to` with a `turbo_confirm` binds `submit-once#disable` to `turbo:submit-start`, which fires only after the confirm is accepted. `scripts/write_failures.sh` checks every write offline, with a 500 and with a stale token.

No `setTimeout` or `setInterval`. React to events through Stimulus actions, and wait on the promise a request returns. Enforced by `spec/lib/javascript_rules_spec.rb`, which also scans the JavaScript the verify scripts run.
