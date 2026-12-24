// Service worker dedicato alle notifiche push dei compleanni.
// Sta in una cartella sua (scope /salvadanaio/push/) per non sostituire il
// service worker di Flutter.

const RADICE = new URL('../', self.location).href;
const ICONA = RADICE + 'icons/Icon-192.png';

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
  let dati = {};
  try {
    dati = event.data ? event.data.json() : {};
  } catch (_errore) {
    try {
      dati = { body: event.data ? event.data.text() : '' };
    } catch (_errore2) {
      dati = {};
    }
  }
  const titolo =
    typeof dati.title === 'string' && dati.title.trim()
      ? dati.title
      : 'Compleanni';
  const opzioni = {
    body: typeof dati.body === 'string' ? dati.body : '',
    icon: ICONA,
    lang: 'it',
    tag: 'compleanno',
    data: { url: RADICE },
  };
  event.waitUntil(self.registration.showNotification(titolo, opzioni));
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(
    (async () => {
      const finestre = await self.clients.matchAll({
        type: 'window',
        includeUncontrolled: true,
      });
      for (const finestra of finestre) {
        if ('focus' in finestra) {
          try {
            return await finestra.focus();
          } catch (_errore) {
            // Prova la prossima finestra.
          }
        }
      }
      return self.clients.openWindow(RADICE);
    })(),
  );
});
