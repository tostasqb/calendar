import { Controller } from "@hotwired/stimulus"

// Search as you type: a short pause after each keystroke, then the results
// frame reloads (the address follows, so back and reload keep the query).
export default class extends Controller {
  changed() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.element.requestSubmit(), 250)
  }
}
