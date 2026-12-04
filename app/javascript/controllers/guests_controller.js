import { Controller } from "@hotwired/stimulus"

// The guests field (events/_guests_field): each guest a chip; typing a name,
// a company or an address suggests people he knows (/people/suggest, his
// saved contacts and everyone he's met). Enter or a tap adds the highlighted
// one; a typed address is added as it is (Enter, a comma, leaving the field).
// Backspace in an empty field takes the last chip off. The form still posts
// the plain list of addresses (the hidden field), plus whatever is still
// typed: a name that's no address fails the form's check ("aren't all email
// addresses") instead of quietly leaving that guest out.
export default class extends Controller {
  static targets = ["chips", "input", "list", "value"]
  static values = { url: String }
  static EMAIL = /^[^\s@,;]+@[^\s@,;]+\.[^\s@,;]+$/

  connect() {
    this.guests = this.valueTarget.value.split(/[\s,;]+/).filter(Boolean).map((email) => ({ email, name: null }))
    this.items = []
    this.active = -1
    this.render()
    this.form = this.element.closest("form")
    this.onFormData = (event) => {
      const typed = this.inputTarget.value.trim()
      if (typed) event.formData.set(this.valueTarget.name, [ ...this.guests.map((guest) => guest.email), typed ].join(", "))
    }
    this.form?.addEventListener("formdata", this.onFormData)
  }

  disconnect() {
    this.form?.removeEventListener("formdata", this.onFormData)
  }

  focus(event) {
    if (event.target === event.currentTarget || event.target === this.chipsTarget) this.inputTarget.focus()
  }

  search() {
    const text = this.inputTarget.value
    // Pasted or typed separators: every complete address becomes a chip.
    if (/[,;\n]/.test(text)) {
      const parts = text.split(/[,;\n]+/)
      const rest = parts.pop()
      parts.map((part) => part.trim()).filter((part) => this.constructor.EMAIL.test(part)).forEach((email) => this.add(email))
      this.inputTarget.value = rest.trimStart()
    }
    clearTimeout(this.timer)
    const query = this.inputTarget.value.trim()
    if (query.length < 2) return this.hide()
    this.timer = setTimeout(() => this.fetch(query), 150)
  }

  async fetch(query) {
    const response = await fetch(`${this.urlValue}?q=${encodeURIComponent(query)}`, { headers: { Accept: "application/json" } })
    if (!response.ok || query !== this.inputTarget.value.trim()) return
    const taken = new Set(this.guests.map((guest) => guest.email))
    this.items = (await response.json()).filter((person) => !taken.has(person.email))
    this.active = this.items.length ? 0 : -1
    this.show()
  }

  key(event) {
    const open = !this.listTarget.hidden && this.items.length
    if (event.key === "ArrowDown" && open) { event.preventDefault(); this.move(1) }
    else if (event.key === "ArrowUp" && open) { event.preventDefault(); this.move(-1) }
    else if (event.key === "Enter") {
      // Enter adds a guest; it never sends the form from this field.
      event.preventDefault()
      if (open && this.active >= 0) this.pick(this.items[this.active])
      else this.commit()
    } else if (event.key === "Escape" && open) { event.preventDefault(); event.stopPropagation(); this.hide() }
    else if (event.key === "Backspace" && this.inputTarget.value === "" && this.guests.length) {
      this.remove(this.guests[this.guests.length - 1].email)
    }
  }

  // Leaving the field keeps a complete address that was typed.
  commit() {
    const email = this.inputTarget.value.trim().replace(/[,;]$/, "")
    if (this.constructor.EMAIL.test(email)) {
      this.add(email)
      this.inputTarget.value = ""
    }
    setTimeout(() => this.hide(), 150)
  }

  pick(person) {
    this.add(person.email, person.name)
    this.inputTarget.value = ""
    this.hide()
    this.inputTarget.focus()
  }

  add(email, name = null) {
    email = email.toLowerCase()
    if (!this.guests.some((guest) => guest.email === email)) this.guests.push({ email, name })
    this.render()
    this.changed()
  }

  remove(email) {
    this.guests = this.guests.filter((guest) => guest.email !== email)
    this.render()
    this.changed()
  }

  changed() {
    this.valueTarget.value = this.guests.map((guest) => guest.email).join(", ")
    this.valueTarget.dispatchEvent(new Event("change", { bubbles: true }))
  }

  move(step) {
    this.active = (this.active + step + this.items.length) % this.items.length
    this.show()
  }

  render() {
    this.chipsTarget.replaceChildren(...this.guests.map((guest) => {
      const chip = document.createElement("li")
      chip.className = "guests__chip"
      chip.title = guest.email
      const label = document.createElement("span")
      label.textContent = guest.name || guest.email
      const remove = document.createElement("button")
      remove.type = "button"
      remove.className = "guests__remove"
      remove.setAttribute("aria-label", `Remove ${guest.name || guest.email}`)
      remove.textContent = "×"
      remove.addEventListener("click", () => this.remove(guest.email))
      chip.append(label, remove)
      return chip
    }))
    this.inputTarget.placeholder = this.guests.length ? "Add another" : "Name or email"
  }

  show() {
    if (!this.items.length) return this.hide()
    this.listTarget.replaceChildren(...this.items.map((person, index) => {
      const option = document.createElement("li")
      option.className = "guests__option"
      option.setAttribute("role", "option")
      option.id = `${this.listTarget.id}-${index}`
      option.setAttribute("aria-selected", String(index === this.active))
      const avatar = document.createElement("span")
      avatar.className = "guests__initials"
      avatar.setAttribute("aria-hidden", "true")
      avatar.textContent = person.initials
      const text = document.createElement("span")
      text.className = "guests__text"
      const name = document.createElement("strong")
      name.textContent = person.name || person.email
      const detail = document.createElement("span")
      detail.textContent = person.name ? `${person.email} · ${person.detail}` : person.detail
      text.append(name, detail)
      option.append(avatar, text)
      // mousedown, not click: it lands before the field's blur hides the list.
      option.addEventListener("mousedown", (event) => { event.preventDefault(); this.pick(person) })
      return option
    }))
    this.listTarget.hidden = false
    this.inputTarget.setAttribute("aria-expanded", "true")
    if (this.active >= 0) this.inputTarget.setAttribute("aria-activedescendant", `${this.listTarget.id}-${this.active}`)
  }

  hide() {
    this.listTarget.hidden = true
    this.items = []
    this.inputTarget.setAttribute("aria-expanded", "false")
    this.inputTarget.removeAttribute("aria-activedescendant")
  }
}
