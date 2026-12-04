import { Controller } from "@hotwired/stimulus"

// Every <select> in the app (application.js puts this on each): the browser's
// own menu gives way to one of ours, in the app's look. A button shows the
// choice (with its calendar's colour, when an option has data-color); its
// menu lists the options under their groups (a calendar's account), the
// current one ticked. Long lists (time zones) get a filter box.
//
// The real <select> stays in the form, hidden, and is what's posted: picking
// sets it and fires its "change", so everything listening to it (autosubmit,
// "where it lands", Repeats) works as before. Keyboard: arrows, Enter or
// Space, Escape, Tab, and typing a few letters, as in a native select.
export default class extends Controller {
  static SEARCH_FROM = 12

  connect() {
    const select = this.element
    if (select.multiple || select.size > 1) return
    // A page Turbo restored from its cache already carries a copy of the UI.
    if (select.nextElementSibling?.classList.contains("select-ui")) select.nextElementSibling.remove()
    this.ui = document.createElement("div")
    this.ui.className = `select-ui${select.classList.contains("select--inline") ? " select-ui--inline" : ""}`
    this.button = document.createElement("button")
    this.button.type = "button"
    this.button.className = "select-ui__button"
    this.button.id = `${select.id || `select-${Math.random().toString(36).slice(2)}`}-button`
    this.button.setAttribute("aria-haspopup", "listbox")
    this.button.setAttribute("aria-expanded", "false")
    const label = select.id && document.querySelector(`label[for="${select.id}"]`)
    if (label) {
      label.htmlFor = this.button.id
      label.id ||= `${select.id}-label`
      this.labelId = label.id
    }
    this.ui.append(this.button)
    select.after(this.ui)
    select.classList.add("select-native")
    select.tabIndex = -1

    this.onButton = () => (this.menu ? this.close() : this.open())
    this.onKey = (event) => this.key(event)
    this.onRender = () => this.render()
    this.onOutside = (event) => { if (this.menu && !this.ui.contains(event.target) && !this.menu.contains(event.target)) this.close() }
    // The menu hangs on <body> (a card or sheet that scrolls would cut it
    // off), placed under the button: anything scrolling moves the button, so
    // it closes.
    this.onScroll = (event) => { if (this.menu && !this.menu.contains(event.target)) this.close() }
    this.button.addEventListener("click", this.onButton)
    this.ui.addEventListener("keydown", this.onKey)
    select.addEventListener("change", this.onRender)
    select.addEventListener("select:refresh", this.onRender)
    document.addEventListener("mousedown", this.onOutside)
    window.addEventListener("scroll", this.onScroll, true)
    window.addEventListener("resize", this.onScroll)
    this.render()
  }

  disconnect() {
    if (!this.ui) return
    document.removeEventListener("mousedown", this.onOutside)
    window.removeEventListener("scroll", this.onScroll, true)
    window.removeEventListener("resize", this.onScroll)
    this.close()
    this.element.removeEventListener("change", this.onRender)
    this.element.removeEventListener("select:refresh", this.onRender)
    this.ui.remove()
    this.element.classList.remove("select-native")
    this.element.removeAttribute("tabindex")
  }

  get selected() { return this.element.selectedOptions[0] }

  render() {
    const option = this.selected
    this.button.replaceChildren()
    if (option) this.button.append(...this.face(option, option.dataset.face))
    this.button.insertAdjacentHTML("beforeend", '<svg class="select-ui__chevron" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 9l6 6 6-6"/></svg>')
    const value = this.button.querySelector(".select-ui__text")
    if (value) {
      value.id = `${this.button.id}-value`
      this.button.setAttribute("aria-labelledby", [ this.labelId, value.id ].filter(Boolean).join(" "))
    }
  }

  // An option's colour dot (a calendar's) and its words (or, on the closed
  // box, its data-face: a main calendar shows its account).
  face(option, words = null) {
    const parts = []
    const color = option.dataset.color
    if (color && /^#[0-9a-f]{6}$/i.test(color)) {
      const dot = document.createElement("span")
      dot.className = "select-ui__dot"
      dot.style.setProperty("--cal", color)
      parts.push(dot)
    }
    const text = document.createElement("span")
    text.className = "select-ui__text"
    text.textContent = words || option.textContent
    parts.push(text)
    return parts
  }

  // [{ heading }, { option }, …] in order, filtered by what's typed.
  entries(filter = "") {
    const query = fold(filter)
    const list = []
    const add = (option) => { if (!option.disabled && (!query || fold(option.textContent).includes(query))) list.push({ option }) }
    for (const child of this.element.children) {
      if (child.tagName === "OPTGROUP") {
        const options = [ ...child.children ]
        const before = list.length
        options.forEach(add)
        if (list.length > before) list.splice(before, 0, { heading: child.label })
      } else {
        add(child)
      }
    }
    return list
  }

  open() {
    this.menu = document.createElement("div")
    this.menu.className = "select-ui__menu"
    if (this.element.options.length > this.constructor.SEARCH_FROM) {
      this.search = document.createElement("input")
      this.search.type = "search"
      this.search.className = "select-ui__search"
      this.search.placeholder = "Type to filter"
      this.search.setAttribute("aria-label", "Filter")
      this.search.addEventListener("input", () => { this.fill(this.search.value); this.place() })
      this.menu.append(this.search)
    }
    this.list = document.createElement("div")
    this.list.className = "select-ui__list"
    this.list.setAttribute("role", "listbox")
    this.list.id = `${this.button.id}-list`
    if (this.labelId) this.list.setAttribute("aria-labelledby", this.labelId)
    this.menu.append(this.list)
    this.menu.addEventListener("keydown", this.onKey)
    document.body.append(this.menu)
    this.button.setAttribute("aria-expanded", "true")
    this.button.setAttribute("aria-controls", this.list.id)
    this.fill("")
    this.place()
    ;(this.search || this.button).focus()
    this.scrollToActive()
  }

  // Under the button, or above it when there's no room below; never past
  // the window's edges.
  place() {
    const box = this.button.getBoundingClientRect()
    const menu = this.menu
    menu.style.minWidth = `${Math.max(box.width, this.ui.classList.contains("select-ui--inline") ? 240 : 0)}px`
    const width = menu.offsetWidth
    const height = menu.offsetHeight
    const below = window.innerHeight - box.bottom - 12
    const up = height > below && box.top > below
    menu.style.left = `${Math.max(8, Math.min(box.left, window.innerWidth - width - 8))}px`
    menu.style.top = `${up ? Math.max(8, box.top - 6 - height) : box.bottom + 6}px`
  }

  fill(filter) {
    this.items = []
    this.list.replaceChildren(...this.entries(filter).map(({ heading, option }) => {
      if (heading !== undefined) {
        const head = document.createElement("div")
        head.className = "select-ui__group"
        head.textContent = heading
        head.setAttribute("role", "presentation")
        return head
      }
      const item = document.createElement("div")
      item.className = "select-ui__option"
      item.setAttribute("role", "option")
      item.id = `${this.list.id}-${this.items.length}`
      item.setAttribute("aria-selected", String(option === this.selected))
      item.append(...this.face(option))
      item.insertAdjacentHTML("beforeend", '<svg class="select-ui__check" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>')
      // mousedown: it lands before the button loses focus.
      item.addEventListener("mousedown", (event) => { event.preventDefault(); this.choose(option) })
      item.addEventListener("mousemove", () => this.activate(this.items.findIndex((it) => it.item === item)))
      this.items.push({ item, option })
      return item
    }))
    const current = this.items.findIndex((it) => it.option === this.selected)
    this.activate(filter ? 0 : Math.max(0, current))
  }

  activate(index) {
    if (!this.items?.length) return
    this.active = Math.min(Math.max(index, 0), this.items.length - 1)
    this.items.forEach(({ item }, i) => item.classList.toggle("is-active", i === this.active))
    const target = this.search || this.button
    target.setAttribute("aria-activedescendant", this.items[this.active].item.id)
  }

  scrollToActive() {
    this.items?.[this.active]?.item.scrollIntoView({ block: "nearest" })
  }

  choose(option) {
    const changed = this.element.value !== option.value
    this.element.value = option.value
    if (changed) this.element.dispatchEvent(new Event("change", { bubbles: true }))
    this.render()
    this.close()
    this.button.focus()
  }

  close() {
    if (!this.menu) return
    this.menu.remove()
    this.menu = this.list = this.search = this.items = null
    this.button.setAttribute("aria-expanded", "false")
    this.button.removeAttribute("aria-controls")
    this.button.removeAttribute("aria-activedescendant")
  }

  key(event) {
    const open = Boolean(this.menu)
    const step = (by) => { event.preventDefault(); this.activate(this.active + by); this.scrollToActive() }
    switch (event.key) {
      case "ArrowDown":
        if (!open) { event.preventDefault(); return this.open() }
        return step(1)
      case "ArrowUp":
        if (!open) { event.preventDefault(); return this.open() }
        return step(-1)
      case "Home": if (open) { event.preventDefault(); this.activate(0); this.scrollToActive() } return
      case "End": if (open) { event.preventDefault(); this.activate(this.items.length - 1); this.scrollToActive() } return
      case "Enter":
        if (open) { event.preventDefault(); const it = this.items[this.active]; if (it) this.choose(it.option) }
        return
      case " ":
        if (!open) { event.preventDefault(); return this.open() }
        if (event.target === this.search) return
        event.preventDefault()
        if (this.items[this.active]) this.choose(this.items[this.active].option)
        return
      case "Escape":
        // Only the menu closes, not the dialog or sheet around it.
        if (open) { event.preventDefault(); event.stopPropagation(); this.close(); this.button.focus() }
        return
      case "Tab":
        if (open) this.close()
        return
    }
    // Typing a few letters jumps there (with a filter box, it filters).
    if (event.key.length === 1 && !event.metaKey && !event.ctrlKey && event.target !== this.search) {
      clearTimeout(this.typed?.timer)
      const text = (this.typed?.text || "") + event.key.toLowerCase()
      this.typed = { text, timer: setTimeout(() => { this.typed = null }, 700) }
      const match = [ ...this.element.options ].find((option) => fold(option.textContent).startsWith(fold(text)))
      if (!match) return
      if (open) {
        const index = this.items.findIndex((it) => it.option === match)
        if (index >= 0) { this.activate(index); this.scrollToActive() }
      } else {
        this.choose(match)
      }
    }
  }
}

function fold(text) {
  return text.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim()
}
