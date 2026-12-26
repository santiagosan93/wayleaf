import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  connect() {
    this.dropped = false
    this.catchingUp = false
    this.observer = new MutationObserver((changes) => this.follow(changes.at(-1).target))
    this.observer.observe(this.element, { subtree: true, attributeFilter: ["connected"] })
  }

  disconnect() {
    this.observer.disconnect()
  }

  follow(source) {
    if (!source.hasAttribute("connected")) {
      this.dropped = true
    } else if (this.dropped) {
      this.dropped = false
      this.catchingUp = true
      Turbo.visit(window.location.href, { action: "replace" })
    }
  }

  keep(event) {
    if (this.catchingUp && event.target.hasAttribute("data-catch-up-keep")) event.preventDefault()
  }

  finish() {
    this.catchingUp = false
  }
}
