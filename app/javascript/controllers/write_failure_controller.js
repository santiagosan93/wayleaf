import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["message"]

  hide() {
    this.messageTarget.hidden = true
  }

  report({ detail: { success, fetchResponse } }) {
    if (success || fetchResponse?.clientError) return

    this.messageTarget.hidden = false
  }
}
