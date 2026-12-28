const CACHE_VERSION = "encar-stays-v1"
const APP_SHELL = [
  "/offline.html",
  "/icon-192.png",
  "/icon.png",
  "/apple-touch-icon.png"
]

self.addEventListener("install", event => {
  event.waitUntil(
    caches.open(CACHE_VERSION)
      .then(cache => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  )
})

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys.filter(key => key !== CACHE_VERSION).map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  )
})

self.addEventListener("fetch", event => {
  const request = event.request
  const url = new URL(request.url)

  if (request.method !== "GET" || url.origin !== self.location.origin) return

  if (request.mode === "navigate") {
    if (url.pathname === "/tv") {
      event.respondWith(fetch(request).then(response => {
        if (response.status >= 500 || response.status === 429) return retryTV()
        return response
      }).catch(retryTV))
      return
    }
    event.respondWith(
      fetch(request).catch(() => caches.match("/offline.html"))
    )
    return
  }

  if (url.pathname.startsWith("/assets/") || APP_SHELL.includes(url.pathname)) {
    event.respondWith(cacheStaticAsset(request))
  }
})

function retryTV() {
  return new Response(`<!doctype html><html lang="es">
    <meta charset="utf-8"><meta http-equiv="refresh" content="12;url=/tv">
    <title>Encar Stays TV</title>
    <body data-tv-retry style="background:#102e23;color:#fff9ea;text-align:center;padding-top:30vh;font:2vw sans-serif">
      <h1>Encar Stays</h1>Esperando conexión. La pantalla se actualizará sola.
    </body></html>`, {
    headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" }
  })
}

async function cacheStaticAsset(request) {
  const cachedResponse = await caches.match(request)
  if (cachedResponse) return cachedResponse

  const response = await fetch(request)

  if (response.ok) {
    const cache = await caches.open(CACHE_VERSION)
    await cache.put(request, response.clone())
  }

  return response
}
