import { Controller } from "@hotwired/stimulus"

// The phone's week (design: Calendar · Week): the strip above the list of
// days. Tapping a day scrolls to it, the week opens on today, and the strip
// marks whichever day is at the top of the list while scrolling.
export default class extends Controller {
  connect() {
    this.pin()
    this.days = [...document.querySelectorAll(".agenda__day[id^='day-']")]
    if (!this.days.length || getComputedStyle(this.days[0].parentElement).display === "none") return
    const today = this.element.querySelector("[aria-current=date]")
    if (today) document.querySelector(today.getAttribute("href"))?.scrollIntoView({ block: "start" })
    this.observer = new IntersectionObserver((entries) => this.seen(entries), { rootMargin: "-120px 0px -60% 0px" })
    this.days.forEach((day) => this.observer.observe(day))
  }

  disconnect() {
    this.observer?.disconnect()
  }

  // The header sticks with only the strip showing: it's pinned at minus the
  // height above the strip, and each day's header sits just under it.
  pin() {
    const head = this.element.closest(".cal-head")
    if (!head || getComputedStyle(head).position !== "sticky") return
    head.style.setProperty("--pin", `${-this.element.offsetTop + 4}px`)
    document.documentElement.style.setProperty("--under-strip", `${this.element.offsetHeight + 12}px`)
  }

  go(event) {
    event.preventDefault()
    document.querySelector(event.currentTarget.getAttribute("href"))?.scrollIntoView({ behavior: "smooth", block: "start" })
  }

  seen(entries) {
    const top = entries.filter((e) => e.isIntersecting).sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top)[0]
    if (!top) return
    this.element.querySelectorAll("a").forEach((a) => a.classList.toggle("is-in-view", a.getAttribute("href") === `#${top.target.id}`))
  }
}
