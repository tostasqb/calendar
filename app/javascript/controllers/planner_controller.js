import { Controller } from "@hotwired/stimulus"

// The desk's planner (calendar/_planner): links marked data-panel (an event,
// "New") and clicks on free time open in the side panel instead of a new
// page. On a phone the panel isn't there and links work as usual.
export default class extends Controller {
  static targets = ["frame"]

  connect() {
    this.hint = this.frameTarget.innerHTML
    this.onClick = (event) => this.click(event)
    this.onOpen = (event) => this.open(event.detail.url)
    document.addEventListener("click", this.onClick)
    // Flipping a calendar in the rail reloads the page in place (a morph):
    // an event open in the panel stays open.
    this.onMorph = (event) => { if (event.target === this.frameTarget && this.frameTarget.getAttribute("src")) event.preventDefault() }
    document.addEventListener("turbo:before-morph-element", this.onMorph)
    this.element.addEventListener("planner:open", this.onOpen)
    if (this.frameTarget.getAttribute("src")) this.element.classList.add("planner--open")
  }

  disconnect() {
    document.removeEventListener("click", this.onClick)
    document.removeEventListener("turbo:before-morph-element", this.onMorph)
    this.element.removeEventListener("planner:open", this.onOpen)
  }

  get desk() {
    return this.frameTarget.offsetParent !== null
  }

  click(event) {
    const link = event.target.closest("a[data-panel]")
    if (!link || !this.desk || event.metaKey || event.ctrlKey || event.shiftKey) return
    event.preventDefault()
    this.open(link.href)
    this.element.querySelectorAll(".is-selected").forEach((el) => el.classList.remove("is-selected"))
    if (link.classList.contains("block")) link.classList.add("is-selected")
  }

  open(url) {
    this.frameTarget.src = url
    this.element.classList.add("planner--open")
  }

  close() {
    this.frameTarget.removeAttribute("src")
    this.frameTarget.innerHTML = this.hint
    this.element.classList.remove("planner--open")
    this.element.querySelectorAll(".is-selected").forEach((el) => el.classList.remove("is-selected"))
  }
}
