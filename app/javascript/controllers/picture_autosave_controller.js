import SectionAutosaveController from "controllers/section_autosave_controller"

export default class extends SectionAutosaveController {
  boxTargetConnected(box) {
    this.saved?.set(box.value, box.checked)
  }

  queue(event) {
    this.failed = false
    super.queue(event)
  }

  drain() {
    if (!this.sending) this.running = super.drain()

    return this.running
  }

  async save(url, on) {
    const response = await super.save(url, on)
    if (!response?.ok) this.failed = true

    return response
  }

  async download(event) {
    if (!this.sending) return

    event.preventDefault()
    const { href } = event.currentTarget
    await this.running
    if (!this.failed) window.location.assign(href)
  }
}
