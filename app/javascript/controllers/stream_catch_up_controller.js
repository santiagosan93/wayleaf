import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  static targets = ["list"]
  static values = { url: String }

  connect() {
    this.dropped = false
    this.observer = new MutationObserver((changes) => this.follow(changes.at(-1).target))
    this.observer.observe(this.element, { subtree: true, attributeFilter: ["connected"] })
  }

  disconnect() {
    this.observer.disconnect()
    this.request?.abort()
  }

  follow(source) {
    if (!source.hasAttribute("connected")) {
      this.dropped = true
    } else if (this.dropped) {
      this.dropped = false
      this.catchUp()
    }
  }

  async catchUp() {
    this.request?.abort()
    this.request = new AbortController()
    const response = await fetch(this.urlValue, { signal: this.request.signal, redirect: "manual" }).catch(() => null)
    if (response?.type === "opaqueredirect") return Turbo.visit(window.location.href, { action: "replace" })
    if (!response?.ok) return

    const fresh = document.createElement("template")
    fresh.innerHTML = await response.text()
    Turbo.morphElements(this.listTarget, fresh.content.firstElementChild)
  }
}
