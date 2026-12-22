---
paths:
  - "app/controllers/**"
---

# Controllers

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

An autosaved field sends one per-field set operation (`on=true` for one key), never the whole collection. Last write wins on a whole set, and per-key sets commute. The no-JavaScript fallback may save the whole set in one submit, because one submit cannot race itself.

A form that updates a whole record carries `lock_version`. A save from a form opened before another save answers 409 with a plain message, keeps what was typed, and overwrites nothing (see `ReadingGroup#revise`).
