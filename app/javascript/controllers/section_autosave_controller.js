import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  static targets = ["box", "message"]
  static values = { token: String }

  connect() {
    this.saved = new Map(this.boxTargets.map((box) => [box.value, box.checked]))
    this.wanted = new Map()
    this.sending = false
    this.unsavedSinceSubmit = false
  }

  queue({ target, params }) {
    this.messageTarget.hidden = true
    this.unsavedSinceSubmit = true
    this.wanted.set(target.value, { on: target.checked, url: params.url })
    this.drain()
  }

  markSubmit() {
    this.unsavedSinceSubmit = this.sending
  }

  keep(event) {
    if (this.unsavedSinceSubmit && event.target === this.element) event.preventDefault()
  }

  async drain() {
    if (this.sending) return

    this.sending = true
    while (this.wanted.size > 0) {
      const [key, { on, url }] = this.wanted.entries().next().value
      this.wanted.delete(key)

      const response = await this.save(url, on)
      if (response?.ok) {
        this.saved.set(key, on)
      } else if (response?.type === "opaqueredirect") {
        this.wanted.clear()
        this.unsavedSinceSubmit = false
        Turbo.visit(window.location.href, { action: "replace" })
        break
      } else {
        this.revert()
        break
      }
    }
    this.sending = false
  }

  async save(url, on) {
    try {
      return await fetch(url, {
        method: "PATCH",
        headers: { "X-CSRF-Token": this.tokenValue },
        body: new URLSearchParams({ on }),
        redirect: "manual",
        keepalive: true
      })
    } catch {
      return null
    }
  }

  revert() {
    this.wanted.clear()
    this.boxTargets.forEach((box) => { box.checked = this.saved.get(box.value) })
    this.messageTarget.hidden = false
  }
}
