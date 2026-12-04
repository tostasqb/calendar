import { Controller } from "@hotwired/stimulus"

// The desk's top bar: results as he types (a short pause after each key), in
// a panel under the box: the search page's own results, loaded into it. Esc,
// a click elsewhere, emptying the box or following a result closes it.
export default class extends Controller {
  static targets = ["input", "pop", "frame"]

  changed() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.load(), 200)
  }

  load() {
    const q = this.inputTarget.value.trim()
    if (!q) return this.close()
    const url = new URL(this.element.querySelector("form").action)
    url.searchParams.set("q", q)
    this.frameTarget.src = url.pathname + url.search
    this.popTarget.hidden = false
  }

  close() {
    clearTimeout(this.timer)
    this.popTarget.hidden = true
  }

  key(event) {
    if (event.key !== "Escape" || this.popTarget.hidden) return
    this.close()
    this.inputTarget.blur()
  }

  outside(event) {
    if (!this.element.contains(event.target) || (this.popTarget.contains(event.target) && event.target.closest("a"))) this.close()
  }
}
