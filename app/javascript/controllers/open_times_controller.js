import { Controller } from "@hotwired/stimulus"

// "Your open times" (a new event with someone): a chip sets the form's Day
// and Starts, and the form hears it as a change (its "where it lands" check).
export default class extends Controller {
  pick(event) {
    const chip = event.currentTarget
    const form = this.element.closest("form")
    this.set(form.querySelector('[name="event_form[date]"]'), chip.dataset.date)
    this.set(form.querySelector('[name="event_form[start]"]'), chip.dataset.start)
    this.element.querySelectorAll("[aria-pressed]").forEach((el) => el.setAttribute("aria-pressed", String(el === chip)))
  }

  set(input, value) {
    if (!input) return
    input.value = value
    input.dispatchEvent(new Event("change", { bubbles: true }))
  }
}
