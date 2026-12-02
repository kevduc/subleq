/* global PRECACHE */
importScripts('./precache.js');

const scope = self.registration.scope;
const cachePrefix = `subleq:${scope}:`;
const cacheName = `${cachePrefix}${PRECACHE.version}`;
const urls = new Set(PRECACHE.files.map((file) => new URL(file, scope).href));
const entry = new URL('index.html', scope).href;

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(cacheName).then((cache) => cache.addAll(
    [...urls].map((url) => new Request(url, { cache: 'reload' }))
  )));
  // Leave this worker waiting while a previous build is open in another window.
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.filter((name) => name.startsWith(cachePrefix) && name !== cacheName)
      .map((name) => caches.delete(name)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  const isAppNavigation = request.mode === 'navigate' &&
    (url.origin + url.pathname === scope || url.origin + url.pathname === entry);
  const target = isAppNavigation ? entry : request.url;
  if (!urls.has(target)) return;

  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    return (await cache.match(target)) ?? fetch(request);
  })());
});
