import { Controller } from "@hotwired/stimulus"

// "+" and "+ New": a new event starts on the day in view, as Google
// Calendar's does. The view says which (the calendar header's new-date: the
// Day's day, today in a week or 3 days that has it, else their first day,
// Month's chosen day); on a phone's Week, the day scrolled to the top of the
// list (week_strip marks it), never one before that. Outside the calendar:
// today, as the server picks.
export default class extends Controller {
  connect() { this.plain = this.element.getAttribute("href") }

  stamp() {
    const url = new URL(this.plain, window.location.href)
    const date = dayInView()
    if (date) url.searchParams.set("date", date)
    this.element.href = url.toString()
  }
}

function dayInView() {
  const head = document.querySelector(".cal-head[data-new-date]")
  if (!head) return null
  const date = head.dataset.newDate
  const seen = head.querySelector(".strip a.is-in-view")?.getAttribute("href")?.replace("#day-", "")
  // ISO dates sort as text.
  return /^\d{4}-\d\d-\d\d$/.test(seen || "") && seen > date ? seen : date
}
