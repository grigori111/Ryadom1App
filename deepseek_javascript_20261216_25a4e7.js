const CACHE_VERSION = 'ryadom-v1';
const CACHE_NAME = `ryadom-cache-${CACHE_VERSION}`;
const PRECACHE_URLS = [
  './',
  './index.html',
  './admin.html',
  './manifest.json',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './icons/icon-maskable-192.png',
  './icons/icon-maskable-512.png'
];
self.addEventListener('install', event => {
  console.log('[SW] Установка...');
  event.waitUntil(caches.open(CACHE_NAME).then(cache => cache.addAll(PRECACHE_URLS.map(url => new Request(url, { cache: 'reload' })))).then(() => self.skipWaiting()).catch(err => console.error('[SW] Ошибка:', err)));
});
self.addEventListener('activate', event => {
  console.log('[SW] Активация...');
  event.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k.startsWith('ryadom-cache-') && k !== CACHE_NAME).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', event => {
  const { request } = event;
  const url = new URL(request.url);
  if (request.method !== 'GET') return;
  const isSameOrigin = url.origin === self.location.origin;
  if (!isSameOrigin) {
    event.respondWith(fetch(request).catch(() => {
      if (url.hostname.includes('google.com')) return new Response('<div style="padding:20px;text-align:center;font-family:sans-serif;color:#6b7280;">Карта недоступна офлайн</div>', { headers: { 'Content-Type': 'text/html; charset=utf-8' } });
      return new Response('', { status: 503, statusText: 'Offline' });
    }));
    return;
  }
  const isHTML = request.headers.get('accept')?.includes('text/html') || url.pathname.endsWith('.html') || url.pathname === '/' || url.pathname === '';
  if (isHTML) { event.respondWith(networkFirst(request)); return; }
  const isStatic = url.pathname.endsWith('.js') || url.pathname.endsWith('.css') || url.pathname.endsWith('.json') || url.pathname.endsWith('.png') || url.pathname.endsWith('.jpg') || url.pathname.endsWith('.svg') || url.pathname.endsWith('.ico');
  if (isStatic) { event.respondWith(cacheFirst(request)); return; }
  event.respondWith(networkFirst(request));
});
async function cacheFirst(request) {
  const cache = await caches.open(CACHE_NAME);
  const cached = await cache.match(request);
  if (cached) return cached;
  try { const response = await fetch(request); if (response && response.status === 200) cache.put(request, response.clone()); return response; }
  catch (err) { return new Response('', { status: 503, statusText: 'Offline' }); }
}
async function networkFirst(request) {
  const cache = await caches.open(CACHE_NAME);
  try { const response = await fetch(request); if (response && response.status === 200) cache.put(request, response.clone()); return response; }
  catch (err) { const cached = await cache.match(request); if (cached) return cached; if (request.mode === 'navigate') { const fallback = await cache.match('./index.html'); if (fallback) return fallback; } return new Response('<div style="padding:40px;text-align:center;font-family:sans-serif;">Нет соединения с интернетом</div>', { status: 503, headers: { 'Content-Type': 'text/html; charset=utf-8' } }); }
}
self.addEventListener('message', event => { if (event.data && event.data.type === 'SKIP_WAITING') self.skipWaiting(); });
self.addEventListener('push', event => { if (!event.data) return; const data = event.data.json(); event.waitUntil(self.registration.showNotification(data.title || 'Рядом', { body: data.body || '', icon: './icons/icon-192.png', badge: './icons/icon-192.png' })); });
self.addEventListener('notificationclick', event => { event.notification.close(); event.waitUntil(clients.matchAll({ type: 'window' }).then(clientList => { for (const client of clientList) { if (client.url.includes('index.html') && 'focus' in client) return client.focus(); } if (clients.openWindow) return clients.openWindow('./index.html'); })); });