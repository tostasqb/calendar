import { Controller } from "@hotwired/stimulus"

// The phone's sheet (layouts/application): an event, a new one, an edit
// slide up over the view instead of replacing it (design: Sheets & people).
// Links marked data-panel (events, Meet) or data-sheet (the tab bar's +) and
// a tap on empty time open here below 900px; a desk has the planner's panel
// (or, outside the calendar, plain pages).
//
// Half height first, so what was tapped still shows above it; "More", the
// handle or a drag up make it full. Closing (the ×, the dim, a drag down,
// Escape, the phone's Back) slides it down and leaves the view as it was.
//
// History: opening adds a step of its own, so Back closes the sheet rather
// than leaving the page. Going back over it must not look like Turbo's own
// Back, or Turbo would "restore" the view from its cache (an older copy): so
// while the sheet is open, the view's entry carries no Turbo state, and
// Turbo takes the step back as a plain one (it only re-marks the entry).
// Leaving for elsewhere (a save, a link out) first goes back over the
// sheet's step, then visits: a save replaces the view's own entry, so Back
// never finds the page as it was before the save.
export default class extends Controller {
  static targets = ["panel", "frame"]
  static LEAVE_MS = 200

  connect() {
    this.onClick = (event) => this.click(event)
    this.onOpen = (event) => this.open(event.detail.url)
    this.onLoad = () => this.loaded()
    this.onPop = () => this.popped()
    this.onKey = (event) => { if (event.key === "Escape" && this.isOpen) this.close() }
    // What the sheet can't show (a page with no sheet in it) opens as that page.
    this.onMissing = (event) => {
      if (event.target !== this.frameTarget) return
      event.preventDefault()
      const { visit, response } = event.detail
      this.leaveFor(() => visit(response))
    }
    // A refresh (morph) puts the page back as the server drew it, sheet shut.
    this.onRender = () => { if (this.element.hidden) this.reset() }
    // A save from the sheet (application.js's "visit" stream action).
    this.onSaved = (event) => {
      event.preventDefault()
      const url = event.detail.url
      this.leaveFor(() => window.Turbo.visit(url, { action: "replace" }))
    }
    document.addEventListener("click", this.onClick)
    document.addEventListener("sheet:open", this.onOpen)
    document.addEventListener("keydown", this.onKey)
    document.addEventListener("turbo:frame-missing", this.onMissing)
    document.addEventListener("turbo:render", this.onRender)
    // Turbo never keeps a picture of the page with the sheet open: Back would
    // bring that picture back, sheet and all.
    this.onCache = () => { if (this.isOpen) this.reset() }
    document.addEventListener("turbo:before-cache", this.onCache)
    // Leaving for another page with the sheet open (a link inside it, a save
    // that lands elsewhere): the sheet's own history step goes back to being
    // Turbo's, so Back from that page returns to this one.
    this.onVisit = (event) => {
      if (!this.pushed) return
      event.preventDefault()
      const url = event.detail.url
      this.leaveFor(() => window.Turbo.visit(url))
    }
    document.addEventListener("turbo:before-visit", this.onVisit)
    document.addEventListener("sheet:saved", this.onSaved)
    window.addEventListener("popstate", this.onPop)
    this.frameTarget.addEventListener("turbo:frame-load", this.onLoad)
    this.panelTarget.addEventListener("touchstart", (event) => this.dragStart(event), { passive: true })
    this.panelTarget.addEventListener("touchmove", (event) => this.dragMove(event), { passive: false })
    this.panelTarget.addEventListener("touchend", () => this.dragEnd())
  }

  disconnect() {
    document.removeEventListener("click", this.onClick)
    document.removeEventListener("sheet:open", this.onOpen)
    document.removeEventListener("keydown", this.onKey)
    document.removeEventListener("turbo:frame-missing", this.onMissing)
    document.removeEventListener("turbo:render", this.onRender)
    document.removeEventListener("turbo:before-cache", this.onCache)
    document.removeEventListener("turbo:before-visit", this.onVisit)
    document.removeEventListener("sheet:saved", this.onSaved)
    window.removeEventListener("popstate", this.onPop)
    this.setPageInert(false)
  }

  get isOpen() { return !this.element.hidden }

  // A desk: the planner's panel takes these, or they're plain pages.
  get desk() { return window.matchMedia("(min-width: 900px)").matches }

  click(event) {
    if (this.desk || event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    const link = event.target.closest("a[data-panel], a[data-sheet]")
    if (!link) return
    event.preventDefault()
    this.open(link.href)
  }

  open(url) {
    this.element.classList.remove("sheet--full")
    this.frameTarget.removeAttribute("src")
    this.frameTarget.src = url
    if (this.isOpen) return
    this.element.hidden = false
    this.panelTarget.style.transform = ""
    requestAnimationFrame(() => this.element.classList.add("sheet--in"))
    document.documentElement.classList.add("sheet-open")
    this.setPageInert(true)
    if (!this.pushed) {
      history.replaceState({ sheetBase: true }, "", window.location.href)
      history.pushState({ sheet: true }, "", window.location.href)
      this.pushed = true
    }
  }

  // Shut, back over the sheet's step, then `then` (a visit).
  leaveFor(then) {
    if (this.isOpen) this.reset()
    if (!this.pushed) return then()
    this.pushed = false
    this.afterPop = then
    this.skipPop = true
    history.back()
  }

  // An edit, or a form with errors, wants the whole height; focus goes in.
  loaded() {
    if (this.frameTarget.querySelector("[data-sheet-full]")) this.element.classList.add("sheet--full")
    const title = this.frameTarget.querySelector("h1")
    if (title) {
      title.id ||= "sheet-title"
      this.panelTarget.setAttribute("aria-labelledby", title.id)
    }
    if (!this.panelTarget.contains(document.activeElement)) this.panelTarget.focus({ preventScroll: true })
  }

  expand() { this.element.classList.add("sheet--full") }

  toggle() { this.element.classList.toggle("sheet--full") }

  close() {
    if (!this.isOpen) return
    this.leave(() => this.leaveFor(() => {}))
  }

  // A step back over the sheet's own entry: ours (close, leaveFor), or his
  // (Back while it's open).
  popped() {
    if (this.skipPop) {
      this.skipPop = false
      const then = this.afterPop
      this.afterPop = null
      then?.()
    } else if (this.pushed) {
      this.pushed = false
      if (this.isOpen) this.leave(() => this.reset())
    }
  }

  leave(then) {
    this.element.classList.remove("sheet--in")
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return then()
    setTimeout(then, this.constructor.LEAVE_MS)
  }

  reset() {
    this.element.hidden = true
    this.element.classList.remove("sheet--in", "sheet--full")
    this.panelTarget.style.transform = ""
    this.frameTarget.removeAttribute("src")
    this.frameTarget.replaceChildren()
    document.documentElement.classList.remove("sheet-open")
    this.setPageInert(false)
  }

  // Everything but the sheet is out of reach (and out of the screen reader's
  // way) while it's open.
  setPageInert(inert) {
    for (const part of document.body.children) {
      if (part !== this.element && part.tagName !== "SCRIPT") part.inert = inert
    }
  }

  // A finger on the sheet: down (with nothing scrolled inside) follows the
  // finger and closes past a quarter of its height or on a flick; up makes
  // it full. Fields and anything scrolling keep their own gestures.
  dragStart(event) {
    const target = event.target
    if (target.closest("input, select, textarea, .choices, .open-times__chips")) return
    const scroller = this.frameTarget
    if (scroller.scrollTop > 0 && !target.closest(".sheet__head")) return
    this.drag = { y: event.touches[0].clientY, t: event.timeStamp, dy: 0 }
  }

  dragMove(event) {
    if (!this.drag) return
    const dy = event.touches[0].clientY - this.drag.y
    this.drag.dy = dy
    if (dy > 6) {
      event.preventDefault()
      this.panelTarget.style.transition = "none"
      this.panelTarget.style.transform = `translateY(${dy}px)`
    }
  }

  dragEnd() {
    const drag = this.drag
    this.drag = null
    if (!drag) return
    this.panelTarget.style.transition = ""
    const speed = drag.dy / Math.max(1, performance.now() - drag.t)
    if (drag.dy > this.panelTarget.offsetHeight / 4 || (drag.dy > 30 && speed > 0.6)) return this.close()
    this.panelTarget.style.transform = ""
    if (drag.dy < -40) this.expand()
  }
}
