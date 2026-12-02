import { Controller } from "@hotwired/stimulus"

// "Back" on a page reached from elsewhere in the app goes back there (the
// week, the inbox), like the browser's back; landed on directly (a
// notification, a shared link), it follows its own href instead. Turbo
// doesn't update document.referrer, so application.js counts the pages
// this tab has shown.
export default class extends Controller {
  go(event) {
    if ((window.calendarPagesShown || 0) > 1 && window.history.length > 1) {
      event.preventDefault()
      window.history.back()
    }
  }
}
