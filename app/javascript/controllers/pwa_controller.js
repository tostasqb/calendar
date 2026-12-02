import { Controller } from "@hotwired/stimulus"

// Registers the service worker. Only the owner's layout attaches this: the
// guest pages never install or get controlled by it.
export default class extends Controller {
  connect() {
    if ("serviceWorker" in navigator) navigator.serviceWorker.register("/service-worker", { scope: "/" })
  }
}
