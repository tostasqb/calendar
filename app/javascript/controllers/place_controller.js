import { Controller } from "@hotwired/stimulus"

// An event's "Where" (events/_form): as he types, places he has used before
// and Google Maps' suggestions (/places/suggest). Arrows and Enter, or a tap,
// pick one; anything else he types stays as typed. One session token per
// search, as Google asks, renewed after a pick.
export default class extends Controller {
  static targets = ["input", "list"]
  static values = { url: String }

  connect() {
    this.items = []
    this.renew()
  }

  renew() {
    this.session = crypto.randomUUID ? crypto.randomUUID() : String(Date.now()) + Math.random().toString(36).slice(2)
  }

  search() {
    clearTimeout(this.timer)
    const query = this.inputTarget.value.trim()
    if (query.length < 2) return this.hide()
    this.timer = setTimeout(() => this.fetch(query), 220)
  }

  async fetch(query) {
    const params = new URLSearchParams({ q: query, session: this.session })
    const response = await fetch(`${this.urlValue}?${params}`, { headers: { Accept: "application/json" } })
    if (!response.ok || query !== this.inputTarget.value.trim()) return
    this.items = await response.json()
    this.active = -1
    this.show()
  }

  key(event) {
    if (this.listTarget.hidden || !this.items.length) return
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault()
      const step = event.key === "ArrowDown" ? 1 : -1
      this.active = (this.active + step + this.items.length) % this.items.length
      this.show()
    } else if (event.key === "Enter" && this.active >= 0) {
      event.preventDefault()
      this.pick(this.items[this.active])
    } else if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      this.hide()
    }
  }

  pick(place) {
    this.inputTarget.value = place.text
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
    this.hide()
    this.renew()
  }

  blur() { setTimeout(() => this.hide(), 150) }

  show() {
    if (!this.items.length) return this.hide()
    const rows = this.items.map((place, index) => {
      const option = document.createElement("li")
      option.className = "place__option"
      option.setAttribute("role", "option")
      option.id = `${this.listTarget.id}-${index}`
      option.setAttribute("aria-selected", String(index === this.active))
      option.insertAdjacentHTML("beforeend", place.used
        ? '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/></svg>'
        : '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/></svg>')
      const text = document.createElement("span")
      text.className = "place__text"
      const main = document.createElement("strong")
      main.textContent = place.main
      text.append(main)
      if (place.secondary) {
        const secondary = document.createElement("span")
        secondary.textContent = place.secondary
        text.append(secondary)
      }
      option.append(text)
      option.addEventListener("mousedown", (event) => { event.preventDefault(); this.pick(place) })
      return option
    })
    // Google's terms: its suggestions say where they come from.
    if (this.items.some((place) => !place.used)) {
      const credit = document.createElement("li")
      credit.className = "place__credit"
      credit.setAttribute("role", "presentation")
      credit.textContent = "Powered by Google"
      rows.push(credit)
    }
    this.listTarget.replaceChildren(...rows)
    this.listTarget.hidden = false
    this.inputTarget.setAttribute("aria-expanded", "true")
    if (this.active >= 0) this.inputTarget.setAttribute("aria-activedescendant", `${this.listTarget.id}-${this.active}`)
    else this.inputTarget.removeAttribute("aria-activedescendant")
  }

  hide() {
    this.listTarget.hidden = true
    this.inputTarget.setAttribute("aria-expanded", "false")
    this.inputTarget.removeAttribute("aria-activedescendant")
  }
}
