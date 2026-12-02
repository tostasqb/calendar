import { Controller } from "@hotwired/stimulus"

// Turns this device's notifications on and off (Settings › Notifications).
// Only the browser knows its state, so the server renders a line for every
// state and this shows the true one:
//
//   checking    — still asking the browser
//   install     — an iPhone outside the installed app: Web Push only exists
//                 in a home-screen web app there (iOS ≥ 16.4)
//   unsupported — no Service Worker / Push in this browser
//   blocked     — he said no; only the browser's settings can undo it
//   off / failed / working / on
//
// On every visit an existing subscription is posted again, which also
// restores it after signing out and back in on this device.
export default class extends Controller {
  static targets = ["when"]
  static values = { key: String, url: String }

  connect() {
    this.standalone = window.matchMedia("(display-mode: standalone)").matches || navigator.standalone === true
    this.refresh()
  }

  async refresh() {
    if (isIPhone() && !this.standalone) return this.render("install")
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) return this.render("unsupported")
    if (Notification.permission === "denied") return this.render("blocked")
    try {
      this.registration = await this.register()
      let subscription = await this.registration.pushManager.getSubscription()
      // Made with other keys: it can't receive anything. Drop it.
      if (subscription && !sameKey(subscription.options?.applicationServerKey, base64UrlToBytes(this.keyValue))) {
        await subscription.unsubscribe()
        subscription = null
      }
      if (subscription && Notification.permission === "granted") return this.render((await this.save(subscription)) ? "on" : "off")
      this.render("off")
    } catch {
      this.render("unsupported")
    }
  }

  // subscribe() asks for the permission itself, first thing in the tap:
  // Safari only shows the prompt inside the user's gesture.
  async activate(event) {
    event.preventDefault()
    this.render("working")
    try {
      const registration = this.registration || await this.register()
      const subscription = await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: base64UrlToBytes(this.keyValue) })
      this.render((await this.save(subscription)) ? "on" : "failed")
    } catch {
      this.render(Notification.permission === "denied" ? "blocked" : "failed")
    }
  }

  async deactivate(event) {
    event.preventDefault()
    const subscription = await this.registration?.pushManager.getSubscription()
    if (subscription) {
      await this.request("DELETE", { subscription: { endpoint: subscription.endpoint } })
      await subscription.unsubscribe()
    }
    this.render("off")
  }

  async register() {
    await navigator.serviceWorker.register("/service-worker", { scope: "/" })
    return navigator.serviceWorker.ready
  }

  async save(subscription) {
    const response = await this.request("POST", { subscription: subscription.toJSON() })
    return response.ok
  }

  request(method, body) {
    return fetch(this.urlValue, {
      method,
      redirect: "manual",
      credentials: "same-origin",
      headers: {
        "Content-Type": "application/json",
        Accept: "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content
      },
      body: JSON.stringify(body)
    })
  }

  render(state) {
    this.element.dataset.pushState = state
    this.whenTargets.forEach((element) => { element.hidden = !element.dataset.pushStates.split(" ").includes(state) })
  }
}

// iPadOS asks for the desktop site, so it says "Macintosh"; touch gives it away.
function isIPhone() {
  return /iPhone|iPad|iPod/.test(navigator.userAgent) || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)
}

function base64UrlToBytes(value) {
  const base64 = (value + "=".repeat((4 - (value.length % 4)) % 4)).replace(/-/g, "+").replace(/_/g, "/")
  return Uint8Array.from(atob(base64), (char) => char.charCodeAt(0))
}

function sameKey(buffer, bytes) {
  if (!buffer) return true
  const key = new Uint8Array(buffer)
  return key.length === bytes.length && key.every((byte, i) => byte === bytes[i])
}
