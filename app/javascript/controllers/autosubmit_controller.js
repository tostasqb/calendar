import { Controller } from "@hotwired/stimulus"

// Submits its form when a switch, radio or select changes: settings save
// the moment the owner flips them, no Save button.
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
