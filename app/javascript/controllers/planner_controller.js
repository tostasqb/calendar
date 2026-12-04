import { Controller } from "@hotwired/stimulus"

// The desk's planner (calendar/_planner; 900px and up): nothing leaves the
// view. An event (links marked data-panel) opens in a card beside it; a
// click on free time (grid_click) opens a new event in a card beside the
// slot. Edit, "+ New" and the card's "More options" grow the card into a
// dialog in the middle, over a dim. Escape, the ×, the dim or a click
// elsewhere closes it. On a phone the sheet does all this (sheet_controller).
export default class extends Controller {
  static targets = ["quick", "quickFrame", "dim"]
  static values = { open: String }

  connect() {
    this.onClick = (event) => this.click(event)
    document.addEventListener("click", this.onClick)
    this.onQuick = (event) => this.quick(event.detail.url, event.detail.slot, event.detail.x)
    this.element.addEventListener("planner:quick", this.onQuick)
    // Whatever the card can't show (a page without the card's frame in it)
    // opens as the page it is, never as "Content missing".
    this.onMissing = (event) => {
      if (event.target !== this.quickFrameTarget) return
      event.preventDefault()
      event.detail.visit(event.detail.response)
    }
    document.addEventListener("turbo:frame-missing", this.onMissing)
    // A form (an edit, the whole new-event form) needs the room of a dialog.
    this.onLoad = () => this.loaded()
    this.quickFrameTarget.addEventListener("turbo:frame-load", this.onLoad)
    this.onKey = (event) => { if (event.key === "Escape" && !this.quickTarget.hidden) this.closeQuick() }
    document.addEventListener("keydown", this.onKey)
    // A click anywhere but the card closes it; on the grid or another event
    // it then opens again there.
    this.onOutside = (event) => {
      if (this.quickTarget.hidden || this.quickTarget.contains(event.target) || this.wide) return
      // A select box's menu hangs on <body>, but it's the card's.
      if (event.target.closest("[data-controller~=grid-click], a[data-panel], .select-ui__menu")) return
      this.closeQuick()
    }
    document.addEventListener("mousedown", this.onOutside)
    // Turbo never keeps a picture of the page with the card open.
    this.onCache = () => this.closeQuick()
    document.addEventListener("turbo:before-cache", this.onCache)
    // ?e= (a booked link's "See it in the calendar"): the card on a desk, the
    // sheet on a phone (once the sheet's controller is listening).
    // The ?e= leaves the address first, or Back or a refresh opens it again.
    if (this.openValue) {
      const url = new URL(location.href)
      url.searchParams.delete("e")
      history.replaceState(history.state, "", url)
    }
    if (this.openValue && this.desk) this.quick(this.openValue)
    else if (this.openValue) setTimeout(() => document.dispatchEvent(new CustomEvent("sheet:open", { detail: { url: this.openValue } })))
  }

  disconnect() {
    document.removeEventListener("click", this.onClick)
    document.removeEventListener("turbo:frame-missing", this.onMissing)
    document.removeEventListener("keydown", this.onKey)
    document.removeEventListener("mousedown", this.onOutside)
    document.removeEventListener("turbo:before-cache", this.onCache)
    this.element.removeEventListener("planner:quick", this.onQuick)
  }

  get desk() { return window.matchMedia("(min-width: 900px)").matches }
  get wide() { return this.quickTarget.classList.contains("quick--wide") }

  click(event) {
    if (!this.desk || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    // A link with a desk address of its own (Month's day number: its week).
    const desk = event.target.closest("a[data-desk-href]")
    if (desk) {
      event.preventDefault()
      return window.Turbo.visit(desk.dataset.deskHref)
    }
    // An event in the view, or "+ New" in the top bar (outside the planner).
    const link = event.target.closest("a[data-panel]")
    if (!link || this.quickTarget.contains(link)) return
    event.preventDefault()
    const inView = this.element.contains(link)
    this.quick(link.href, inView ? link : null, event.clientX)
    this.element.querySelectorAll(".is-selected").forEach((el) => el.classList.remove("is-selected"))
    if (inView) link.classList.add("is-selected")
  }

  // Beside what was clicked (an event, a marked slot): to its right if
  // there's room, else to its left; something as wide as the day (Day view),
  // beside the pointer. Nothing to stand beside ("+ New"): a dialog.
  quick(url, anchor = null, x = 0) {
    const card = this.quickTarget
    document.querySelectorAll(".block--pending").forEach((el) => { if (el !== anchor) el.remove() })
    this.quickFrameTarget.removeAttribute("src")
    this.quickFrameTarget.replaceChildren()
    this.quickFrameTarget.src = url
    card.hidden = false
    this.setWide(!anchor)
    if (!anchor) return
    const box = anchor.getBoundingClientRect()
    const width = card.offsetWidth || 380
    const gap = 12
    const fits = (left) => left >= 8 && left + width <= window.innerWidth - 8
    const left = [ box.right + gap, box.left - gap - width, x + 24, x - 24 - width ].find(fits) ?? Math.max(8, window.innerWidth - width - 8)
    card.style.left = `${left}px`
    card.style.top = `${Math.max(72, Math.min(box.top - 40, window.innerHeight - 480))}px`
  }

  loaded() {
    if (this.quickFrameTarget.querySelector("[data-sheet-full]")) this.setWide(true)
    const title = this.quickFrameTarget.querySelector("h1, h2")
    if (title) {
      title.id ||= "quick-title"
      this.quickTarget.setAttribute("aria-labelledby", title.id)
    }
  }

  setWide(wide) {
    this.quickTarget.classList.toggle("quick--wide", wide)
    this.quickTarget.setAttribute("aria-modal", String(wide))
    this.dimTarget.hidden = !wide
    if (wide) {
      this.quickTarget.style.left = ""
      this.quickTarget.style.top = ""
    }
  }

  closeQuick() {
    if (!this.hasQuickTarget || this.quickTarget.hidden) return
    this.quickTarget.hidden = true
    this.dimTarget.hidden = true
    this.quickTarget.classList.remove("quick--wide")
    this.quickFrameTarget.removeAttribute("src")
    this.quickFrameTarget.replaceChildren()
    document.querySelectorAll(".block--pending").forEach((el) => el.remove())
    this.element.querySelectorAll(".is-selected").forEach((el) => el.classList.remove("is-selected"))
  }
}
