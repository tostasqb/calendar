import { Controller } from "@hotwired/stimulus"

// The hour grid spans the whole day and scrolls (inside the planner on a
// desk, with the page on a phone), as Google Calendar's does. It opens at
// opens-at (minutes from midnight: two hours before now on today's week, else
// the morning), just under the pinned day names. Stepping to another week or
// day keeps where he'd scrolled to, until the next full load. A swipe's
// neighbour (a preview beside the pane) shows the same hours and never
// changes what's remembered.
let remembered = null

export default class extends Controller {
  static values = { opensAt: Number }
  static LEAD = 12 // px left above the hour shown first, so its label isn't cut

  connect() {
    this.column = this.element.querySelector(".week__col")
    if (!this.column) return
    const preview = Boolean(this.element.closest(".swipe-pane--neighbour"))
    // After layout: before it the column has no height and nothing scrolls.
    requestAnimationFrame(() => {
      if (!this.element.isConnected) return
      this.scroller = scrollerOf(this.element)
      this.show(remembered ?? this.opensAtValue)
      if (preview) return
      this.onScroll = () => { remembered = this.minutesAtTop() }
      this.target().addEventListener("scroll", this.onScroll, { passive: true })
    })
  }

  disconnect() {
    if (this.onScroll) this.target().removeEventListener("scroll", this.onScroll)
  }

  target() { return this.scroller || window }

  perMinute() { return this.column.offsetHeight / (24 * 60) }

  // Where the hours start to show: under the pinned day names (inside the
  // scroller on a desk; on a phone, under whatever is pinned at the top).
  topEdge() {
    const pinned = this.element.querySelector(".week__top")
    const pinnedBottom = pinned && getComputedStyle(pinned).position === "sticky" ? pinned.offsetHeight : 0
    const base = this.scroller ? this.scroller.getBoundingClientRect().top : parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--pin")) || 0
    return base + pinnedBottom + this.constructor.LEAD
  }

  show(minutes) {
    if (!this.column.offsetHeight) return // a phone's Week is a list; the grid is hidden
    const by = this.column.getBoundingClientRect().top + minutes * this.perMinute() - this.topEdge()
    if (this.scroller) this.scroller.scrollTop += by
    else window.scrollBy(0, by)
  }

  minutesAtTop() {
    if (!this.column.offsetHeight) return remembered
    return Math.max(0, Math.round((this.topEdge() - this.column.getBoundingClientRect().top) / this.perMinute()))
  }
}

// The nearest ancestor that scrolls up and down, or none (the page does).
function scrollerOf(element) {
  for (let node = element; node && node !== document.body; node = node.parentElement) {
    const overflow = getComputedStyle(node).overflowY
    if ((overflow === "auto" || overflow === "scroll") && node.scrollHeight > node.clientHeight) return node
  }
  return null
}
