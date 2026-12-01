import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { text: String }
  static targets = ["label"]

  async copy() {
    await navigator.clipboard.writeText(this.textValue)
    const label = this.labelTarget.textContent
    this.labelTarget.textContent = "Copied"
    setTimeout(() => { this.labelTarget.textContent = label }, 1800)
  }
}
