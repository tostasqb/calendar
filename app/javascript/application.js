// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// <turbo-stream action="visit" url="…">: a form in the planner's side panel,
// once saved, reloads the whole calendar (with the event open beside it).
import { Turbo } from "@hotwired/turbo-rails"
// A save from the phone's sheet (visit-action="replace") goes through the
// sheet, which first steps back over its own history entry.
Turbo.StreamActions.visit = function () {
  const url = this.getAttribute("url")
  if (this.getAttribute("visit-action") === "replace") {
    const unhandled = document.dispatchEvent(new CustomEvent("sheet:saved", { detail: { url }, cancelable: true }))
    if (unhandled) Turbo.visit(url, { action: "replace" })
  } else {
    Turbo.visit(url)
  }
}

// Pages shown in this tab since it loaded (back_controller: is there an
// in-app page to go back to?).
document.addEventListener("turbo:load", () => { window.calendarPagesShown = (window.calendarPagesShown || 0) + 1 })

// Every select box gets the app's own menu (controllers/select_controller.js),
// including ones a frame or the sheet brings in later.
function enhanceSelects() {
  document.querySelectorAll("select:not([multiple])").forEach((select) => {
    const controllers = (select.dataset.controller || "").split(" ")
    if (!controllers.includes("select")) select.dataset.controller = [ ...controllers, "select" ].filter(Boolean).join(" ")
  })
}
document.addEventListener("turbo:load", enhanceSelects)
document.addEventListener("turbo:frame-load", enhanceSelects)
document.addEventListener("turbo:render", enhanceSelects)
