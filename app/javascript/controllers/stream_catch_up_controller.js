import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  connect() {
    this.dropped = false
    this.observer = new MutationObserver(() => this.catchUp())
    this.observer.observe(this.element, { attributeFilter: ["connected"] })
  }

  disconnect() {
    this.observer.disconnect()
  }

  catchUp() {
    if (!this.element.hasAttribute("connected")) {
      this.dropped = true
    } else if (this.dropped) {
      this.dropped = false
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }
}
