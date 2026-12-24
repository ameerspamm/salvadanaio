// Ponte fra l'app Flutter e le notifiche push del browser.
//
// Su iPhone le notifiche push funzionano solo se l'app è stata aggiunta alla
// schermata Home e aperta dall'icona (iOS 16.4 o successivo).
(function () {
  'use strict';

  // Chiave pubblica VAPID (la chiave privata sta solo nel Worker Cloudflare).
  const VAPID_PUBLIC_KEY =
    'BE58C5wrzh0kPlt1rb99vTsdu9DH8HIC9_fISyre6JdWNOzO1K_fmhFBx3LYX6krYq6zkkD-YjzshNyh0Ymlin8';

  // Indirizzo del Worker Cloudflare (vedi compleanni/push_worker).
  const WORKER_URL = 'https://compleanni-push.ameerspamm.workers.dev';

  function supporto() {
    return (
      typeof window !== 'undefined' &&
      'serviceWorker' in navigator &&
      'PushManager' in window &&
      'Notification' in window
    );
  }

  function installata() {
    if (typeof window === 'undefined') {
      return false;
    }
    const standalone =
      typeof window.matchMedia === 'function' &&
      window.matchMedia('(display-mode: standalone)').matches;
    const iosStandalone = window.navigator.standalone === true;
    return Boolean(standalone || iosStandalone);
  }

  function daBase64Url(testo) {
    const padding = '='.repeat((4 - (testo.length % 4)) % 4);
    const base64 = (testo + padding).replace(/-/g, '+').replace(/_/g, '/');
    const grezzo = atob(base64);
    const bytes = new Uint8Array(grezzo.length);
    for (let i = 0; i < grezzo.length; i++) {
      bytes[i] = grezzo.charCodeAt(i);
    }
    return bytes;
  }

  // Registra (o recupera) il service worker delle notifiche, con scope push/.
  async function registrazionePush() {
    const registrazione = await navigator.serviceWorker.register('push/sw.js', {
      scope: 'push/',
    });
    if (registrazione.active) {
      return registrazione;
    }
    await new Promise((risolvi) => {
      const worker = registrazione.installing || registrazione.waiting;
      if (!worker) {
        risolvi();
        return;
      }
      worker.addEventListener('statechange', () => {
        if (worker.state === 'activated') {
          risolvi();
        }
      });
    });
    return registrazione;
  }

  async function stato() {
    if (!supporto()) {
      return 'non-supportato';
    }
    if (!installata()) {
      return 'non-installata';
    }
    if (Notification.permission === 'denied') {
      return 'negato';
    }
    if (Notification.permission !== 'granted') {
      return 'non-attiva';
    }
    try {
      const registrazione = await registrazionePush();
      const iscrizione = await registrazione.pushManager.getSubscription();
      return iscrizione ? 'ok' : 'non-attiva';
    } catch (_errore) {
      return 'errore';
    }
  }

  // Chiede il permesso e crea la sottoscrizione push.
  // Va chiamata direttamente da un tocco dell'utente (iOS lo richiede).
  async function attiva() {
    if (!supporto()) {
      return 'non-supportato';
    }
    if (!installata()) {
      return 'non-installata';
    }
    if (Notification.permission === 'denied') {
      return 'negato';
    }
    let permesso = Notification.permission;
    if (permesso !== 'granted') {
      try {
        permesso = await Notification.requestPermission();
      } catch (_errore) {
        permesso = 'denied';
      }
    }
    if (permesso !== 'granted') {
      return 'negato';
    }
    try {
      const registrazione = await registrazionePush();
      let iscrizione = await registrazione.pushManager.getSubscription();
      if (!iscrizione) {
        iscrizione = await registrazione.pushManager.subscribe({
          userVisibleOnly: true,
          applicationServerKey: daBase64Url(VAPID_PUBLIC_KEY),
        });
      }
      return iscrizione ? 'ok' : 'errore';
    } catch (_errore) {
      return 'errore';
    }
  }

  // Manda al Worker la sottoscrizione e l'elenco dei compleanni.
  async function sincronizza(jsonCompleanni) {
    if (!supporto() || !installata()) {
      return 'non-attiva';
    }
    let compleanni;
    try {
      compleanni = JSON.parse(jsonCompleanni);
    } catch (_errore) {
      return 'errore';
    }
    try {
      const registrazione = await registrazionePush();
      const iscrizione = await registrazione.pushManager.getSubscription();
      if (!iscrizione) {
        return 'non-attiva';
      }
      const fuso =
        (Intl.DateTimeFormat().resolvedOptions().timeZone ||
          'Europe/Rome');
      const risposta = await fetch(WORKER_URL + '/iscrivi', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          iscrizione: iscrizione.toJSON(),
          compleanni: compleanni,
          fuso: fuso,
        }),
      });
      return risposta.ok ? 'ok' : 'errore';
    } catch (_errore) {
      return 'errore';
    }
  }

  async function disattiva() {
    if (!supporto() || !installata()) {
      return 'non-attiva';
    }
    try {
      const registrazione = await registrazionePush();
      const iscrizione = await registrazione.pushManager.getSubscription();
      if (!iscrizione) {
        return 'ok';
      }
      const dati = iscrizione.toJSON();
      try {
        await fetch(WORKER_URL + '/cancella', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ iscrizione: dati }),
        });
      } catch (_errore) {
        // Il Worker eliminerà l'iscrizione al primo invio fallito (410).
      }
      await iscrizione.unsubscribe();
      return 'ok';
    } catch (_errore) {
      return 'errore';
    }
  }

  window.compleanniPushSupporto = supporto;
  window.compleanniPushInstallata = installata;
  window.compleanniPushStato = stato;
  window.compleanniPushAttiva = attiva;
  window.compleanniPushSincronizza = sincronizza;
  window.compleanniPushDisattiva = disattiva;

  // Prepara il service worker all'avvio, senza chiedere permessi.
  if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => {
      navigator.serviceWorker
        .register('push/sw.js', { scope: 'push/' })
        .catch(() => {});
    });
  }
})();
