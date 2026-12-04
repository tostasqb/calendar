import { Controller } from "@hotwired/stimulus"

// Swipe sideways to the neighbouring day, three days, week or month: a Day ↔
// the days beside it, 3 days ↔ the three before and after, a Week or a
// Month ↔ theirs.
// A shortcut: the ‹ › arrows stay.
//
// Only the content moves (the "pane": the day's timeline, the week's rows,
// the month grid); the header stays and changes in place. The pane follows
// the finger, which may start anywhere on the screen; past a quarter of its
// width, or a quick flick, it slides away.
//
// Both neighbours are fetched once the screen is open, so the one being
// pulled in slides alongside, already drawn, and letting go shows the page
// already in hand. One not fetched yet (a slow network) falls back to a
// visit, with the new pane sliding in on arrival.
//
// It leaves alone a swipe that starts at the very edge (the system's back
// gesture on Android and iOS), one more vertical than sideways (a scroll),
// and one on something that scrolls sideways itself.
export default class extends Controller {
  static targets = ["pane"]
  static values = { prev: String, next: String }
  static EDGE = 24 // px from either side where the system's gestures live
  static SLOP = 10 // px before deciding between swipe and scroll
  static COMMIT = 0.25 // of the screen's width
  static FLICK = 0.5 // px per ms
  static FLICK_MIN = 40 // px: a quick jiggle while tapping isn't a flick
  static GAP = 16 // px between the pane and the neighbour beside it
  static FRESH_MS = 60_000 // a neighbour older than this is fetched again
  static ENTER_KEY = "calendar:swipe-enter"

  connect() {
    this.previews = {}
    this.fetching = {}
    this.onStart = this.start.bind(this)
    this.onMove = this.move.bind(this)
    this.onEnd = this.end.bind(this)
    this.onCancel = this.cancel.bind(this)
    this.onBeforeCache = () => this.reset()
    // Back from the background (hours, maybe): what was fetched may be stale.
    this.onVisible = () => { if (document.visibilityState === "visible") { this.previews = {}; this.prefetch() } }
    this.element.addEventListener("touchstart", this.onStart, { passive: true })
    this.element.addEventListener("touchmove", this.onMove, { passive: false })
    this.element.addEventListener("touchend", this.onEnd)
    this.element.addEventListener("touchcancel", this.onCancel)
    document.addEventListener("visibilitychange", this.onVisible)
    // The page is cached as it looks when left: shifted off-screen,
    // with a neighbour beside it, it would come back that way.
    document.addEventListener("turbo:before-cache", this.onBeforeCache)
    this.enter()
    // After the screen has settled: it comes first.
    this.prefetchTimer = setTimeout(() => this.prefetch(), 300)
  }

  disconnect() {
    clearTimeout(this.prefetchTimer)
    this.element.removeEventListener("touchstart", this.onStart)
    this.element.removeEventListener("touchmove", this.onMove)
    this.element.removeEventListener("touchend", this.onEnd)
    this.element.removeEventListener("touchcancel", this.onCancel)
    document.removeEventListener("visibilitychange", this.onVisible)
    document.removeEventListener("turbo:before-cache", this.onBeforeCache)
  }

  // ── The neighbours, fetched ahead ─────────────────────────────────────
  // Each neighbour once at a time (a touchstart on every scroll asks again),
  // and not at all when the phone is set to save data.
  async prefetch() {
    if (navigator.connection?.saveData) return
    const urls = [ this.prevValue, this.nextValue ].filter((url) => url && !this.fresh(url))
    await Promise.all(urls.map((url) => (this.fetching[url] ||= this.fetchPreview(url))))
    this.element.dataset.swipeReady = ""
  }

  async fetchPreview(url) {
    try {
      const response = await fetch(url, { headers: { Accept: "text/html" }, credentials: "same-origin" })
      // Signed out meanwhile, or anything odd: the plain visit handles it.
      if (!response.ok || response.redirected) return
      const html = await response.text()
      const pane = new DOMParser().parseFromString(html, "text/html").querySelector("[data-swipe-target='pane']")
      if (pane) this.previews[url] = { html, pane, at: Date.now() }
    } catch {
    } finally {
      delete this.fetching[url]
    }
  }

  // Only a recent page is shown as the next screen; an older one would land
  // on a day without what was booked since.
  fresh(url) {
    return this.previews[url]?.at > Date.now() - this.constructor.FRESH_MS
  }

  // The neighbour on the side being pulled from, drawn beside the pane
  // from its fetched page: inert, a picture of what's coming.
  neighbourFor(dx) {
    const url = this.urlFor(dx)
    const preview = url && this.fresh(url) && this.previews[url]
    if (this.neighbour?.url === url) return this.neighbour
    this.removeNeighbour()
    if (!preview) return null
    const node = document.importNode(preview.pane, true)
    node.removeAttribute("data-swipe-target")
    node.querySelectorAll("[data-controller]").forEach((el) => el.removeAttribute("data-controller"))
    node.inert = true
    node.setAttribute("aria-hidden", "true")
    node.classList.add("swipe-pane--neighbour")
    const pane = this.pane
    Object.assign(node.style, { top: `${pane.offsetTop}px`, left: `${pane.offsetLeft}px`, width: `${pane.offsetWidth}px`, transition: "none" })
    // An hour grid scrolls inside its pane: the neighbour gets the same
    // height, so it scrolls too and shows the same hours (grid_scroll).
    if (pane.querySelector(".week__scroll--narrow")) node.style.height = `${pane.offsetHeight}px`
    pane.after(node)
    this.neighbour = { url, node, side: dx > 0 ? -1 : 1 }
    return this.neighbour
  }

  removeNeighbour() {
    this.neighbour?.node.remove()
    this.neighbour = null
  }

  // ── The gesture ────────────────────────────────────────────────────────
  start(event) {
    this.touch = null
    if (event.touches.length > 1 || this.leaving) return
    const { clientX, clientY } = event.touches[0]
    const edge = this.constructor.EDGE
    if (clientX < edge || clientX > window.innerWidth - edge) return
    if (this.scrollsSideways(event.target)) return
    this.touch = { x: clientX, y: clientY, at: event.timeStamp, decided: false, dx: 0 }
    this.prefetch() // only what's missing or stale
  }

  move(event) {
    const touch = this.touch
    if (!touch) return
    const { clientX, clientY } = event.touches[0]
    const dx = clientX - touch.x, dy = clientY - touch.y
    if (!touch.decided) {
      if (Math.abs(dx) < this.constructor.SLOP && Math.abs(dy) < this.constructor.SLOP) return
      if (Math.abs(dx) <= Math.abs(dy) * 1.2) { this.touch = null; return }
      touch.decided = true
      this.pane.style.transition = "none"
    }
    event.preventDefault()
    // Nothing that way: it gives a little, then stops.
    touch.dx = this.urlFor(dx) ? dx : dx / 4
    this.place(touch.dx)
  }

  end(event) {
    const touch = this.touch
    this.touch = null
    if (!touch?.decided) return
    const url = this.urlFor(touch.dx)
    const speed = Math.abs(touch.dx) / Math.max(1, event.timeStamp - touch.at)
    const far = Math.abs(touch.dx) > this.element.offsetWidth * this.constructor.COMMIT
    const flick = speed > this.constructor.FLICK && Math.abs(touch.dx) > this.constructor.FLICK_MIN
    this.pane.style.transition = ""
    if (this.neighbour) this.neighbour.node.style.transition = ""
    if (url && (far || flick)) return this.leave(url, touch.dx < 0 ? "next" : "prev")
    // Back where it was; the neighbour goes back off the side, then away.
    this.place(0)
    const leaving = this.neighbour
    this.neighbour = null
    if (leaving) setTimeout(() => leaving.node.remove(), 200)
  }

  // The system took the touch (its back gesture, say): never navigate too.
  cancel() {
    const touch = this.touch
    this.touch = null
    if (!touch?.decided) return
    this.pane.style.transition = ""
    if (this.neighbour) this.neighbour.node.style.transition = ""
    this.place(0)
    const leaving = this.neighbour
    this.neighbour = null
    if (leaving) setTimeout(() => leaving.node.remove(), 200)
  }

  // The pane at `dx`, and the neighbour (if drawn) a gap beyond it.
  place(dx) {
    this.pane.style.transform = dx ? `translateX(${dx}px)` : ""
    const neighbour = dx ? this.neighbourFor(dx) : this.neighbour
    if (neighbour) {
      const offset = neighbour.side * (this.pane.offsetWidth + this.constructor.GAP)
      neighbour.node.style.transform = `translateX(${offset + dx}px)`
    }
  }

  urlFor(dx) {
    if (!dx) return null
    // A finger moving right reveals what came before.
    return dx > 0 ? this.prevValue : this.nextValue
  }

  // With the neighbour drawn: it slides into place and the page already
  // fetched is shown, so only the header changes. Without: off the side,
  // then a visit, the new pane sliding in on arrival (enter).
  leave(url, direction) {
    this.leaving = true
    const preview = this.neighbour?.url === url && this.fresh(url) && this.previews[url]
    const go = preview
      ? () => window.Turbo.visit(url, { response: { statusCode: 200, redirected: false, responseHTML: preview.html } })
      : () => window.Turbo.visit(url)
    if (!preview) {
      try { sessionStorage.setItem(this.constructor.ENTER_KEY, direction) } catch {}
    }
    if (this.reducedMotion()) return go()
    const width = this.pane.offsetWidth + this.constructor.GAP
    this.pane.classList.add("swipe-pane--leaving")
    this.pane.style.transform = `translateX(${direction === "next" ? -width : width}px)`
    if (preview) {
      this.neighbour.node.classList.add("swipe-pane--leaving")
      this.neighbour.node.style.transform = "translateX(0)"
    }
    setTimeout(go, 170)
  }

  enter() {
    let direction = null
    try {
      direction = sessionStorage.getItem(this.constructor.ENTER_KEY)
      sessionStorage.removeItem(this.constructor.ENTER_KEY)
    } catch {}
    if (!direction || this.reducedMotion()) return
    const pane = this.pane
    pane.classList.add(`swipe-pane--enter-${direction}`)
    pane.addEventListener("animationend", () => pane.classList.remove(`swipe-pane--enter-${direction}`), { once: true })
  }

  reset() {
    this.leaving = false
    this.removeNeighbour()
    this.pane.classList.remove("swipe-pane--leaving")
    this.pane.style.transition = ""
    this.pane.style.transform = ""
  }

  scrollsSideways(target) {
    for (let node = target; node && node !== this.element; node = node.parentElement) {
      if (node.scrollWidth > node.clientWidth && /auto|scroll/.test(getComputedStyle(node).overflowX)) return true
    }
    return false
  }

  get pane() {
    return this.hasPaneTarget ? this.paneTarget : this.element
  }

  reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }
}
