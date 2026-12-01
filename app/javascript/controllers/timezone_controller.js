import { Controller } from "@hotwired/stimulus"

// The guest's time zone, from their browser, the first time they open an
// invite: stored in a cookie the server reads, then the page reloads once
// with times in their zone. Picking another zone overrides it (?tz=).
export default class extends Controller {
  connect() {
    if (document.cookie.split("; ").some((c) => c.startsWith("guest_tz="))) return
    const zone = Intl.DateTimeFormat().resolvedOptions().timeZone
    if (!zone) return
    document.cookie = `guest_tz=${encodeURIComponent(zone)}; path=/; max-age=31536000; samesite=lax`
    Turbo.visit(window.location.href, { action: "replace" })
  }
}
