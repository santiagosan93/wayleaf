import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "label", "submit"]
  static values = { busyText: String }

  connect() {
    this.submitTarget.hidden = this.inputTarget.files.length === 0
  }

  clear() {
    if (this.sending) return

    this.inputTarget.value = ""
    this.submitTarget.hidden = true
  }

  send() {
    if (this.inputTarget.files.length > 0) this.element.requestSubmit()
  }

  start(event) {
    if (this.sending) return event.preventDefault()

    this.sending = true
    this.label = this.labelTarget.textContent
    this.labelTarget.textContent = this.busyTextValue
    this.submitTarget.disabled = true
    this.element.setAttribute("aria-busy", "true")
  }

  restore({ persisted }) {
    if (!persisted || !this.sending) return

    this.sending = false
    this.labelTarget.textContent = this.label
    this.submitTarget.disabled = false
    this.element.removeAttribute("aria-busy")
    this.clear()
  }
}
