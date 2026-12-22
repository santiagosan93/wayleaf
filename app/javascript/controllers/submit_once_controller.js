import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { busyText: String }

  connect() {
    this.restore = this.restore.bind(this)
    window.addEventListener("pageshow", this.restore)
  }

  disconnect() {
    window.removeEventListener("pageshow", this.restore)
  }

  disable(event) {
    const button = event.submitter
    if (!button) return

    this.button = button
    this.label = this.labelOf(button)
    button.disabled = true
    if (this.hasBusyTextValue) this.setLabel(button, this.busyTextValue)
  }

  restore(event) {
    if (!event.persisted || !this.button) return

    this.button.disabled = false
    this.setLabel(this.button, this.label)
  }

  labelOf(button) {
    return button.tagName === "INPUT" ? button.value : button.textContent
  }

  setLabel(button, text) {
    if (button.tagName === "INPUT") button.value = text
    else button.textContent = text
  }
}
