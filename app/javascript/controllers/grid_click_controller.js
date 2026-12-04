import { Controller } from "@hotwired/stimulus"

// The week grid's free space: hovering shows where a new event would start
// (half-hour steps), clicking opens the new event there: on a desk a quick
// card beside the slot (the planner's), on a phone the sheet. Empty space and
// the dashed "Open" blocks both count; a click on an event opens the event.
export default class extends Controller {
  static values = { url: String, firstHour: Number }
  static STEP = 30

  hover(event) {
    if (!this.onEmpty(event)) return this.leave()
    const minutes = this.minutesAt(event)
    this.ghost.style.setProperty("--top", minutes)
    this.ghost.textContent = `+ ${label(this.firstHourValue * 60 + minutes)}`
    this.ghost.hidden = false
  }

  leave() {
    if (this._ghost) this._ghost.hidden = true
  }

  add(event) {
    if (!this.onEmpty(event)) return
    const minutes = this.minutesAt(event)
    const start = label(this.firstHourValue * 60 + minutes)
    const url = `${this.urlValue}&start=${encodeURIComponent(start)}`
    const planner = this.element.closest("[data-controller~=planner]")
    if (planner && window.matchMedia("(min-width: 900px)").matches) {
      // The slot stays marked while its card is open (planner#closeQuick clears it).
      const slot = this.pin(minutes, start)
      planner.dispatchEvent(new CustomEvent("planner:quick", { detail: { url, slot, x: event.clientX } }))
    } else if (document.querySelector("[data-controller~=sheet]")) {
      document.dispatchEvent(new CustomEvent("sheet:open", { detail: { url } }))
    } else {
      window.Turbo.visit(url)
    }
  }

  pin(minutes, start) {
    document.querySelectorAll(".block--pending").forEach((el) => el.remove())
    const slot = document.createElement("div")
    slot.className = "block block--ghost block--pending"
    slot.style.setProperty("--top", minutes)
    slot.style.setProperty("--len", 30)
    slot.textContent = `+ ${start}`
    slot.setAttribute("aria-hidden", "true")
    this.element.append(slot)
    this.leave()
    return slot
  }

  onEmpty(event) {
    return event.target === this.element || event.target === this._ghost || event.target.classList.contains("block--open")
  }

  minutesAt(event) {
    const rect = this.element.getBoundingClientRect()
    const perMinute = rect.height / (parseFloat(getComputedStyle(this.element).getPropertyValue("--hours")) * 60 || 1)
    const step = this.constructor.STEP
    return Math.max(0, Math.floor((event.clientY - rect.top) / perMinute / step) * step)
  }

  get ghost() {
    if (!this._ghost) {
      this._ghost = document.createElement("div")
      this._ghost.className = "block block--ghost"
      this._ghost.style.setProperty("--len", this.constructor.STEP)
      this._ghost.setAttribute("aria-hidden", "true")
      this.element.append(this._ghost)
    }
    return this._ghost
  }
}

function label(minutes) {
  return `${String(Math.floor(minutes / 60)).padStart(2, "0")}:${String(minutes % 60).padStart(2, "0")}`
}
