import { Controller } from "@hotwired/stimulus"

// The guest's "Invite others": one row per person, up to max. New rows come
// from a <template>; the server drops empty ones, so removing a row just
// takes it out of the form.
export default class extends Controller {
  static targets = ["list", "template", "add"]
  static values = { max: Number }

  connect() { this.sync() }

  add() {
    this.listTarget.append(this.templateTarget.content.cloneNode(true))
    this.sync()
    this.listTarget.lastElementChild.querySelector("input")?.focus()
  }

  remove(event) {
    event.currentTarget.closest(".others__row").remove()
    this.sync()
    this.addTarget.focus()
  }

  sync() { this.addTarget.hidden = this.listTarget.children.length >= this.maxValue }
}
