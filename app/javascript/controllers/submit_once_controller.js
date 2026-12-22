import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "message"]
  static values = { busyText: String }

  disable() {
    if (this.hasMessageTarget) this.messageTarget.hidden = true
    this.label = this.labelOf(this.buttonTarget)
    this.buttonTarget.disabled = true
    if (this.hasBusyTextValue) this.setLabel(this.buttonTarget, this.busyTextValue)
  }

  restore(event) {
    if (!event.persisted || this.label === undefined) return

    this.enable()
  }

  fail({ detail: { success } }) {
    if (success || this.label === undefined) return

    this.enable()
    if (this.hasMessageTarget) this.messageTarget.hidden = false
  }

  enable() {
    this.buttonTarget.disabled = false
    this.setLabel(this.buttonTarget, this.label)
  }

  labelOf(button) {
    return button.tagName === "INPUT" ? button.value : button.textContent
  }

  setLabel(button, text) {
    if (button.tagName === "INPUT") button.value = text
    else button.textContent = text
  }
}
