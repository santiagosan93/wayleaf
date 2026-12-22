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

An autosave never sends overlapping requests. It waits for `turbo:submit-end`, declared as an action in the view, then sends the latest state once (see `auto_submit_controller.js`).
