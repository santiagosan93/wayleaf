---
paths:
  - "app/javascript/**"
  - "app/views/**"
---

# Stimulus controllers

A controller reaches the elements it works on through targets, never through `document.querySelector`, `querySelectorAll` or `getElementById`. A controller listens to events through actions declared in the view, including global ones such as `pageshow@window->submit-once#restore`, never through `addEventListener` or `removeEventListener`.

```haml
= form_with url: books_path, data: {controller: "submit-once", action: "submit->submit-once#disable pageshow@window->submit-once#restore"} do |form|
  = form.submit "Upload book", data: {submit_once_target: "button"}
```

An autosave never goes through Turbo form submits. Turbo Drive keeps one form submission at a time and cancels the one in flight when another form is submitted or a link is followed, so overlapping autosave forms lose saves. A list of autosaved controls gets one controller that sends its own `fetch` requests through one queue: one request in flight, the latest wanted state per control, sent in order (see `section_autosave_controller.js`). It always sends the last click, even when it matches what the page last saved, because another tab may have changed the server since the page opened. When a save fails it puts the unsaved controls back to their last saved state and shows a short message in a target. A save answered with a redirect (the record is gone, or the session ended) is not a failure to retry: the controller reloads the page through Turbo, and the page the server sends explains what happened. The view keeps a button inside `%noscript` that saves the form without JavaScript.

A form submitted through Turbo uses `submit-once` with `turbo:submit-end->submit-once#fail` and a `message` target, so a submit that fails with no page to show gives the button back and says the save did not happen, keeping what was typed.

No `setTimeout` or `setInterval`. React to events through Stimulus actions, and wait on the promise a request returns. Enforced by `spec/lib/javascript_rules_spec.rb`, which also scans the JavaScript the verify scripts run.
