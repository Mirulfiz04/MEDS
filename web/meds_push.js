// MEDS browser notifications, through the push/sw.js service worker: the ones
// the open site raises, and server pushes that arrive while it is closed.
// Used from lib/services/browser_notifications_web.dart.
window.medsPush = (() => {
  const scope = new URL('push/', document.baseURI).href;
  const active = (r) => r.active ? r : new Promise((done) => {
    const w = r.installing || r.waiting;
    w.addEventListener('statechange', () => { if (w.state === 'activated') done(r); });
  });
  let registered;
  const reg = () => (registered ??= navigator.serviceWorker
    .register(new URL('push/sw.js', document.baseURI).href, { scope }).then(active));
  const bytes = (b64) => Uint8Array.from(atob(b64.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
  const same = (buf, key) => !!buf && buf.byteLength === key.length && new Uint8Array(buf).every((x, i) => x === key[i]);

  return {
    supported: 'Notification' in window && 'serviceWorker' in navigator,

    async show(title, body, tag, deepLink) {
      const r = await reg();
      await r.showNotification(title, {
        body, tag, icon: new URL('icons/Icon-192.png', document.baseURI).href, data: { deepLink },
      });
    },

    // This browser's push subscription for userId, as JSON, or null without
    // the Push API. A new one when the last was another account's or key's.
    async subscribe(publicKey, userId) {
      const r = await reg();
      if (!r.pushManager) return null;
      const key = bytes(publicKey);
      let sub = await r.pushManager.getSubscription();
      if (sub && (localStorage.getItem('meds_push_user') !== userId || !same(sub.options.applicationServerKey, key))) {
        await sub.unsubscribe();
        sub = null;
      }
      sub ??= await r.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: key });
      localStorage.setItem('meds_push_user', userId);
      return JSON.stringify(sub.toJSON());
    },

    // Ends this browser's subscription; returns its endpoint, or null.
    async unsubscribe() {
      const r = await navigator.serviceWorker.getRegistration(scope);
      const sub = r && r.pushManager && await r.pushManager.getSubscription();
      localStorage.removeItem('meds_push_user');
      if (!sub) return null;
      await sub.unsubscribe();
      return sub.endpoint;
    },

    // fn(deepLink) when a notification is clicked while the site is open.
    onOpen(fn) {
      navigator.serviceWorker.addEventListener('message', (e) => {
        if (e.data && e.data.medsDeepLink) fn(e.data.medsDeepLink);
      });
      navigator.serviceWorker.startMessages();
    },
  };
})();
