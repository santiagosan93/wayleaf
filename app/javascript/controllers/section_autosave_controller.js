import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["box", "message"]
  static values = { token: String }

  connect() {
    this.saved = new Map(this.boxTargets.map((box) => [box.value, box.checked]))
    this.wanted = new Map()
    this.sending = false
  }

  queue({ target, params }) {
    this.messageTarget.hidden = true
    this.wanted.set(target.value, { on: target.checked, url: params.url })
    this.drain()
  }

  async drain() {
    if (this.sending) return

    this.sending = true
    while (this.wanted.size > 0) {
      const [key, { on, url }] = this.wanted.entries().next().value
      this.wanted.delete(key)
      if (this.saved.get(key) === on) continue

      if (await this.save(url, on)) {
        this.saved.set(key, on)
      } else {
        this.revert()
        break
      }
    }
    this.sending = false
  }

  async save(url, on) {
    try {
      const response = await fetch(url, {
        method: "PATCH",
        headers: { "X-CSRF-Token": this.tokenValue },
        body: new URLSearchParams({ on }),
        redirect: "manual",
        keepalive: true
      })
      return response.ok
    } catch {
      return false
    }
  }

  revert() {
    this.wanted.clear()
    this.boxTargets.forEach((box) => { box.checked = this.saved.get(box.value) })
    this.messageTarget.hidden = false
  }
}
