import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  saving = false
  changedWhileSaving = false

  submit() {
    if (this.saving) {
      this.changedWhileSaving = true
      return
    }

    this.saving = true
    this.element.requestSubmit()
  }

  finished() {
    this.saving = false
    if (!this.changedWhileSaving) return

    this.changedWhileSaving = false
    this.submit()
  }
}
