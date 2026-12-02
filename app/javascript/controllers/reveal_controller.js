import { Controller } from "@hotwired/stimulus"

// A row that scrolls sideways (the guest's days): on arrival, its chosen
// item (aria-current="true") is scrolled into view if it's off to the side.
// Only the row moves, never the page.
export default class extends Controller {
  connect() {
    const item = this.element.querySelector('[aria-current="true"]')
    if (!item) return
    const row = this.element
    const left = item.offsetLeft - row.offsetLeft
    const right = left + item.offsetWidth
    if (left < row.scrollLeft || right > row.scrollLeft + row.clientWidth) {
      row.scrollLeft = Math.max(0, left - (row.clientWidth - item.offsetWidth) / 2)
    }
  }
}
