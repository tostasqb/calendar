import { Controller } from "@hotwired/stimulus"

// Repeats (events/_repeat): shows Custom's fields only for Custom, the
// weekdays only for weekly and the day-of-month choice only for monthly, and
// "Ends" only when it repeats. The rhythms are worded for the event's date
// ("Every week on Thursday"), so a new date rewords them.
export default class extends Controller {
  static targets = ["rhythm", "custom", "freq", "weekly", "monthly", "ends", "monthDay", "monthNth"]
  static DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
  static MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
  static ORDINALS = { 1: "first", 2: "second", 3: "third", 4: "fourth", "-1": "last" }

  connect() {
    this.date = this.element.closest("form")?.querySelector('[name="event_form[date]"]')
    this.onDate = () => this.reword()
    this.date?.addEventListener("change", this.onDate)
    this.changed()
    this.reword()
  }

  disconnect() {
    this.date?.removeEventListener("change", this.onDate)
  }

  changed() {
    const rhythm = this.rhythmTarget.value
    const freq = this.freqTarget.value
    this.customTarget.hidden = rhythm !== "CUSTOM"
    this.endsTarget.hidden = rhythm === ""
    this.weeklyTarget.hidden = freq !== "WEEKLY"
    this.monthlyTarget.hidden = freq !== "MONTHLY"
  }

  // Typing in "On" or "After" picks that ending.
  pickEnd(event) {
    const radio = this.endsTarget.querySelector(`input[type=radio][value="${event.target.dataset.repeatEnd}"]`)
    if (radio) radio.checked = true
  }

  reword() {
    const value = this.date?.value
    if (!value) return
    const [y, m, d] = value.split("-").map(Number)
    const day = new Date(y, m - 1, d)
    const weekday = this.constructor.DAYS[day.getDay()]
    const n = Math.floor((d - 1) / 7) + 1
    const nth = this.constructor.ORDINALS[n === 5 ? -1 : n]
    const words = {
      WEEKLY: `Every week on ${weekday}`,
      MONTHLY_NTH: `Every month on the ${nth} ${weekday}`,
      MONTHLY: `Every month on day ${d}`,
      YEARLY: `Every year on ${d} ${this.constructor.MONTHS[m - 1]}`
    }
    for (const option of this.rhythmTarget.options) if (words[option.value]) option.textContent = words[option.value]
    this.monthDayTarget.textContent = `On day ${d}`
    this.monthNthTarget.textContent = `On the ${nth} ${weekday}`
    this.rhythmTarget.dispatchEvent(new Event("select:refresh"))
  }
}
