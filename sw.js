// Permite abrir la app sin internet: red primero, copia guardada como respaldo.
const CACHE = "bitacora-ti-v2";
const FILES = ["./", "manifest.webmanifest", "assets/icon-192.png", "assets/icon-512.png"];
const WAIT = 4000; // con una red muy lenta se muestra la copia y la nueva queda lista para después

self.addEventListener("install", e => {
  self.skipWaiting();
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES.map(f => new Request(f, { cache:"reload" })))));
});
/* Se borran solo las copias viejas de esta app: el dominio se comparte con otros proyectos. */
self.addEventListener("activate", e => e.waitUntil(caches.keys()
  .then(names => Promise.all(names.filter(n => n.startsWith("bitacora-ti-") && n !== CACHE).map(n => caches.delete(n))))
  .then(() => self.clients.claim())));

self.addEventListener("fetch", e => {
  const url = e.request.url.split(/[?#]/)[0];
  if (e.request.method !== "GET" || !url.startsWith(self.registration.scope)) return;
  const key = url.replace(/index\.html$/, "");
  const online = fetch(url, { cache:"no-cache" }).then(async res => {
    if (res.ok) await (await caches.open(CACHE)).put(key, res.clone());
    return res;
  });
  e.waitUntil(online.catch(() => {}));
  e.respondWith((async () => {
    const saved = await (await caches.open(CACHE)).match(key);
    if (!saved) return online;
    const slow = new Promise(done => setTimeout(done, WAIT, saved));
    /* Si la página publicada falla (GitHub caído o publicando), también sirve la copia. */
    return Promise.race([online.then(res => res.ok ? res : saved, () => saved), slow]);
  })());
});
