import { Controller } from "@hotwired/stimulus"

// Keeps the form's "where it lands" panel (a turbo-frame) in step with the
// day, start, length and all-day fields: a short pause after each change,
// then the frame reloads.
export default class extends Controller {
  static targets = ["frame"]
  static values = { url: String, except: String }

  connect() { this.refresh() }

  changed() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.refresh(), 250)
  }

  refresh() {
    const form = this.element
    const value = (name) => form.querySelector(`[name="event_form[${name}]"]`)
    const minutes = form.querySelector('[name="event_form[minutes]"]:checked')?.value || "30"
    const params = new URLSearchParams({
      date: value("date")?.value || "",
      start: value("start")?.value || "",
      minutes,
      all_day: form.querySelector('input[type=checkbox][name="event_form[all_day]"]')?.checked ? "1" : "0",
      except: this.exceptValue
    })
    this.frameTarget.src = `${this.urlValue}?${params}`
  }
}
