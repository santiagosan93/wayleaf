import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "label", "submit"]
  static values = { busyText: String }

  connect() {
    this.submitTarget.hidden = this.inputTarget.files.length === 0
  }

  clear() {
    if (!this.sending) this.inputTarget.value = ""
  }

  send() {
    if (this.sending || this.inputTarget.files.length === 0) return

    this.sending = true
    this.label = this.labelTarget.textContent
    this.labelTarget.textContent = this.busyTextValue
    this.element.setAttribute("aria-busy", "true")
    this.element.requestSubmit()
  }

  restore({ persisted }) {
    if (!persisted || !this.sending) return

    this.sending = false
    this.labelTarget.textContent = this.label
    this.inputTarget.value = ""
    this.element.removeAttribute("aria-busy")
  }
}
