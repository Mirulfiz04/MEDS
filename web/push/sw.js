// MEDS notifications service worker (registered by meds_push.js). It lives in
// push/ so its scope never overlaps Flutter's own service worker.
const APP = new URL('../', self.registration.scope).href; // the site, e.g. /MEDS/

self.addEventListener('install', () => self.skipWaiting());

// A server push (supabase/functions/web-push): shows even with the site closed.
self.addEventListener('push', (event) => {
  const n = event.data ? event.data.json() : {};
  event.waitUntil(self.registration.showNotification(n.title || 'MEDS', {
    body: n.body || '',
    tag: n.tag || '', // the notification_id: replaces the open site's own copy
    icon: APP + 'icons/Icon-192.png',
    data: { deepLink: n.deepLink || null },
  }));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(open(event.notification.data && event.notification.data.deepLink));
});

// Focuses the open site and hands it the deep link, or opens the site on it.
async function open(deepLink) {
  const wins = await clients.matchAll({ type: 'window', includeUncontrolled: true });
  const app = wins.find((w) => w.url.startsWith(APP));
  if (app) {
    if (deepLink) app.postMessage({ medsDeepLink: deepLink });
    await app.focus();
    return;
  }
  await clients.openWindow(deepLink ? APP + '?deeplink=' + encodeURIComponent(deepLink) : APP);
}
