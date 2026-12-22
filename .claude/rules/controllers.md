---
paths:
  - "app/controllers/**"
---

# Controllers

**A controller only does HTTP work.** It finds the record, calls one model method or service, and maps the outcome to a response. Questions about the data, such as comparing records or deciding what happened, belong in the model, which returns an outcome (a symbol is fine) for the controller to map. Choosing the response wording stays in the controller.

```ruby
def create
  @book = Current.grown_up.books.find_by(id: params[:book_id])
  return book_gone unless @book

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

An autosaved field sends one per-field set operation (`on=true` for one key), never the whole collection. Last write wins on a whole set, and per-key sets commute.

A form that edits an existing record sends the values it opened with next to what was typed (`opened[name]`, `opened[sections][]`), and the save applies only what the user changed, under a row lock. Another tab's change to anything else survives. A field another tab also changed answers 409 with a plain message and shows the other change with the typed value on top, so saving again keeps both (see `ReadingGroup#revise`). The no-JavaScript fallback for an autosaved list follows the same rule: it adds and removes only the boxes this page changed. No `lock_version`: a removal must always win over an edit, and optimistic locking makes it fail instead.

A form that creates a record carries a token made when the form was rendered, and a create whose token already made a record returns that record (see `GrownUpBook#add_reading_group`), so a replayed request makes nothing new.

A request for a record that is gone, because another tab removed it or it was never this grown-up's, redirects to the library with a plain notice ("That reading group has been removed.", "That book is already out of your library."), never a bare 404. That includes autosave endpoints such as `ReadingGroupSectionsController`. Look records up with `find_by` and send a missing one to a gone helper (`book_gone`, `group_gone`). Enforced by `Wayleaf/NoFindInControllers`, which flags `find` and the other lookups that raise; a lookup that truly must raise needs an `# exception:` comment with the reason on the line above.

The sign-in check runs before the forgery check (`prepend_before_action` in `Authentication`), so a write from a tab whose session ended lands on sign-in with "You were signed out. Sign in again to carry on." instead of failing on its stale token.
