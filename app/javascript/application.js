// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// <turbo-stream action="visit" url="…">: a form in the planner's side panel,
// once saved, reloads the whole calendar (with the event open beside it).
import { Turbo } from "@hotwired/turbo-rails"
Turbo.StreamActions.visit = function () { Turbo.visit(this.getAttribute("url")) }

// Pages shown in this tab since it loaded (back_controller: is there an
// in-app page to go back to?).
document.addEventListener("turbo:load", () => { window.calendarPagesShown = (window.calendarPagesShown || 0) + 1 })
