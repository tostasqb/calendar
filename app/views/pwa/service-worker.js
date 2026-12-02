// Makes the app installable to the home screen and shows his notifications
// (Alert + PushDeliveryJob on the server). No fetch handler, no cache:
// every screen comes fresh from the server, and guest pages (/b/…) are
// never touched by it (only the owner's layout registers it).
self.addEventListener("install", () => self.skipWaiting())
self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()))

// A tap only ever leads to a path on this origin, outside the guest pages.
function appPath(raw) {
  try {
    const url = new URL(raw, self.location.origin)
    if (url.origin === self.location.origin && !url.pathname.startsWith("/b/")) return url.pathname + url.search
  } catch {}
  return "/"
}

// Every push shows a notification: iOS withdraws the subscription of an app
// that receives pushes without showing them.
self.addEventListener("push", (event) => {
  let data = {}
  try { data = event.data ? event.data.json() : {} } catch {}
  event.waitUntil(self.registration.showNotification(data.title || "Calendar", {
    body: data.body || "",
    tag: data.tag,
    renotify: Boolean(data.tag),
    icon: "/icon-192.png?v=2",
    badge: "/icon-192.png?v=2",
    data: { url: appPath(data.url) }
  }))
})

// Back to the app if it's open (on the page the notification is about),
// else open it there.
self.addEventListener("notificationclick", (event) => {
  event.notification.close()
  const url = appPath(event.notification.data?.url)
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true })
    const open = windows.find((client) => new URL(client.url).origin === self.location.origin && !new URL(client.url).pathname.startsWith("/b/"))
    if (open) {
      try {
        const focused = await open.focus()
        await focused.navigate(url)
        return
      } catch {}
    }
    await self.clients.openWindow(url)
  })())
})
