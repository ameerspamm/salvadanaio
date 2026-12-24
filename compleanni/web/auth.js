// Ponte fra l'app Flutter e l'accesso con Google o con email e password.
//
// - Google: redirect OAuth gestito dal Worker Cloudflare.
// - Email e password: il browser calcola PBKDF2 e manda solo il verifier.
// - La sessione (token firmato) resta in localStorage sul telefono.
(function () {
  'use strict';

  const WORKER_URL = 'https://compleanni-push.ameerspamm.workers.dev';
  const URL_SITO = 'https://ameerspamm.github.io/salvadanaio/';
  const CHIAVE_SESSIONE = 'compleanni.cloud.sessione';
  const CHIAVE_STATO_OAUTH = 'compleanni.cloud.statoOauth';
  const CHIAVE_APPENA_ACCEDUTO = 'compleanni.cloud.appenaAcceduto';
  const ITERAZIONI_PREDEFINITE = 210000;

  function bytesToB64u(bytes) {
    let bin = '';
    for (let i = 0; i < bytes.length; i++) {
      bin += String.fromCharCode(bytes[i]);
    }
    return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }

  function daB64u(testo) {
    const pulito = String(testo || '').replace(/-/g, '+').replace(/_/g, '/');
    const pad = pulito.length % 4 === 0 ? '' : '='.repeat(4 - (pulito.length % 4));
    const grezzo = atob(pulito + pad);
    const bytes = new Uint8Array(grezzo.length);
    for (let i = 0; i < grezzo.length; i++) {
      bytes[i] = grezzo.charCodeAt(i);
    }
    return bytes;
  }

  function normalizzaEmail(valore) {
    return String(valore || '').trim().toLowerCase();
  }

  function emailValida(email) {
    return (
      email.length >= 3 &&
      email.length <= 254 &&
      /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
    );
  }

  function leggiSessione() {
    try {
      const grezzo = localStorage.getItem(CHIAVE_SESSIONE);
      if (!grezzo) {
        return null;
      }
      const dati = JSON.parse(grezzo);
      if (
        !dati ||
        typeof dati.token !== 'string' ||
        typeof dati.email !== 'string'
      ) {
        return null;
      }
      return dati;
    } catch (_errore) {
      return null;
    }
  }

  function salvaSessione(risposta) {
    if (!risposta || !risposta.utente) {
      return;
    }
    try {
      localStorage.setItem(
        CHIAVE_SESSIONE,
        JSON.stringify({
          token: risposta.token,
          email: risposta.utente.email,
          fornitore: risposta.utente.fornitore || 'email',
        }),
      );
    } catch (_errore) {
      // Lo spazio del browser potrebbe essere pieno o bloccato.
    }
  }

  function dimenticaSessione() {
    try {
      localStorage.removeItem(CHIAVE_SESSIONE);
    } catch (_errore) {
      // Niente da fare.
    }
  }

  async function chiama(percorso, opzioni) {
    try {
      const risposta = await fetch(WORKER_URL + percorso, opzioni || {});
      let dati = null;
      try {
        dati = await risposta.json();
      } catch (_errore) {
        dati = null;
      }
      if (!dati || typeof dati !== 'object') {
        return { ok: false, errore: 'risposta' };
      }
      if (!risposta.ok && dati.ok !== false) {
        return { ok: false, errore: 'errore' };
      }
      return dati;
    } catch (_errore) {
      return { ok: false, errore: 'rete' };
    }
  }

  function postJson(percorso, corpo, token) {
    const headers = { 'Content-Type': 'application/json' };
    if (token) {
      headers.Authorization = 'Bearer ' + token;
    }
    return chiama(percorso, {
      method: 'POST',
      headers: headers,
      body: JSON.stringify(corpo || {}),
    });
  }

  let promessaConfig = null;

  function configurazione() {
    if (!promessaConfig) {
      promessaConfig = chiama('/config', { method: 'GET' }).then((risposta) => {
        if (risposta && risposta.ok === true) {
          return risposta;
        }
        return { ok: true, googleClientId: '' };
      });
    }
    return promessaConfig;
  }

  async function derivaVerifier(password, saleB64, iterazioni) {
    const chiave = await crypto.subtle.importKey(
      'raw',
      new TextEncoder().encode(password),
      'PBKDF2',
      false,
      ['deriveBits'],
    );
    const bit = await crypto.subtle.deriveBits(
      {
        name: 'PBKDF2',
        salt: daB64u(saleB64),
        iterations: iterazioni,
        hash: 'SHA-256',
      },
      chiave,
      256,
    );
    return bytesToB64u(new Uint8Array(bit));
  }

  // --- Ritorno dal redirect di Google -------------------------------------

  let promessaGoogle = null;
  let esitoGoogle = null;

  function gestisciRitornoGoogle() {
    const parametri = new URLSearchParams(window.location.search);
    const codice = parametri.get('code');
    const errore = parametri.get('error');
    if (!codice && !errore) {
      return;
    }
    const statoRicevuto = parametri.get('state') || '';
    let statoAtteso = '';
    try {
      statoAtteso = localStorage.getItem(CHIAVE_STATO_OAUTH) || '';
      localStorage.removeItem(CHIAVE_STATO_OAUTH);
    } catch (_errore) {
      statoAtteso = '';
    }
    try {
      window.history.replaceState(
        null,
        '',
        window.location.pathname + window.location.hash,
      );
    } catch (_errore) {
      // L'indirizzo resta con i parametri: Flutter funziona lo stesso.
    }
    if (errore) {
      esitoGoogle = {
        ok: false,
        errore: errore === 'access_denied' ? 'annullato' : 'google',
      };
      return;
    }
    if (!statoAtteso || statoAtteso !== statoRicevuto) {
      esitoGoogle = { ok: false, errore: 'stato' };
      return;
    }
    promessaGoogle = (async () => {
      const risposta = await postJson('/accedi-google', { codice: codice });
      if (risposta.ok === true) {
        salvaSessione(risposta);
        return { ok: true };
      }
      return { ok: false, errore: risposta.errore || 'google' };
    })();
  }

  // --- Funzioni chiamate da Flutter ---------------------------------------

  async function stato() {
    if (promessaGoogle) {
      const esito = await promessaGoogle;
      promessaGoogle = null;
      if (esito.ok) {
        try {
          localStorage.setItem(CHIAVE_APPENA_ACCEDUTO, '1');
        } catch (_errore) {
          // Niente da fare.
        }
      } else {
        esitoGoogle = { ok: false, errore: esito.errore || 'google' };
      }
    }

    let erroreAccesso = null;
    if (esitoGoogle) {
      erroreAccesso = esitoGoogle.errore || 'errore';
      esitoGoogle = null;
    }

    let appenaAcceduto = false;
    try {
      if (localStorage.getItem(CHIAVE_APPENA_ACCEDUTO)) {
        appenaAcceduto = true;
        localStorage.removeItem(CHIAVE_APPENA_ACCEDUTO);
      }
    } catch (_errore) {
      appenaAcceduto = false;
    }

    const sessione = leggiSessione();
    if (!sessione) {
      return {
        connesso: false,
        email: null,
        fornitore: null,
        erroreAccesso: erroreAccesso,
        appenaAcceduto: appenaAcceduto,
      };
    }
    return {
      connesso: true,
      email: sessione.email,
      fornitore: sessione.fornitore || 'email',
      erroreAccesso: erroreAccesso,
      appenaAcceduto: appenaAcceduto,
    };
  }

  async function accediGoogle() {
    const config = await configurazione();
    if (!config.googleClientId) {
      return { ok: false, errore: 'google-non-configurato' };
    }
    const state = bytesToB64u(crypto.getRandomValues(new Uint8Array(16)));
    try {
      localStorage.setItem(CHIAVE_STATO_OAUTH, state);
    } catch (_errore) {
      // Niente da fare.
    }
    const indirizzo = new URL('https://accounts.google.com/o/oauth2/v2/auth');
    indirizzo.searchParams.set('client_id', config.googleClientId);
    indirizzo.searchParams.set('redirect_uri', URL_SITO);
    indirizzo.searchParams.set('response_type', 'code');
    indirizzo.searchParams.set('scope', 'openid email profile');
    indirizzo.searchParams.set('state', state);
    indirizzo.searchParams.set('prompt', 'select_account');
    try {
      window.location.assign(indirizzo.toString());
    } catch (_errore) {
      return { ok: false, errore: 'errore' };
    }
    // La pagina cambia: il risultato si legge al ritorno (gestisciRitornoGoogle).
    return new Promise(() => {});
  }

  async function registra(email, password) {
    const emailPulita = normalizzaEmail(email);
    if (!emailValida(emailPulita)) {
      return { ok: false, errore: 'email' };
    }
    if (typeof password !== 'string' || password.length < 8) {
      return { ok: false, errore: 'password' };
    }
    const rispostaSale = await postJson('/sale', { email: emailPulita });
    if (rispostaSale.ok !== true) {
      return rispostaSale;
    }
    const iterazioni =
      Number(rispostaSale.iterazioni) || ITERAZIONI_PREDEFINITE;
    let verifier;
    try {
      verifier = await derivaVerifier(
        password,
        rispostaSale.sale,
        iterazioni,
      );
    } catch (_errore) {
      return { ok: false, errore: 'crypto' };
    }
    const risposta = await postJson('/registra', {
      email: emailPulita,
      sale: rispostaSale.sale,
      verifier: verifier,
      iterazioni: iterazioni,
    });
    if (risposta.ok === true) {
      salvaSessione(risposta);
    }
    return risposta;
  }

  async function accediEmail(email, password) {
    const emailPulita = normalizzaEmail(email);
    if (!emailValida(emailPulita)) {
      return { ok: false, errore: 'email' };
    }
    if (typeof password !== 'string' || password.length === 0) {
      return { ok: false, errore: 'credenziali' };
    }
    const rispostaSale = await postJson('/sale', { email: emailPulita });
    if (rispostaSale.ok !== true) {
      return rispostaSale;
    }
    const iterazioni =
      Number(rispostaSale.iterazioni) || ITERAZIONI_PREDEFINITE;
    let verifier;
    try {
      verifier = await derivaVerifier(
        password,
        rispostaSale.sale,
        iterazioni,
      );
    } catch (_errore) {
      return { ok: false, errore: 'crypto' };
    }
    const risposta = await postJson('/accedi-email', {
      email: emailPulita,
      verifier: verifier,
    });
    if (risposta.ok === true) {
      salvaSessione(risposta);
    }
    return risposta;
  }

  async function esci() {
    dimenticaSessione();
    return { ok: true };
  }

  async function scarica() {
    const sessione = leggiSessione();
    if (!sessione) {
      return { ok: false, errore: 'non-connesso' };
    }
    const risposta = await chiama('/dati', {
      method: 'GET',
      headers: { Authorization: 'Bearer ' + sessione.token },
    });
    if (risposta.ok !== true && risposta.errore === 'sessione') {
      dimenticaSessione();
    }
    return risposta;
  }

  async function salva(compleanniJson) {
    const sessione = leggiSessione();
    if (!sessione) {
      return { ok: false, errore: 'non-connesso' };
    }
    let compleanni;
    try {
      compleanni = JSON.parse(compleanniJson);
    } catch (_errore) {
      return { ok: false, errore: 'json' };
    }
    const risposta = await chiama('/dati', {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: 'Bearer ' + sessione.token,
      },
      body: JSON.stringify({ compleanni: compleanni }),
    });
    if (risposta.ok !== true && risposta.errore === 'sessione') {
      dimenticaSessione();
    }
    return risposta;
  }

  // Legge subito l'eventuale ritorno da Google, prima che parta Flutter.
  gestisciRitornoGoogle();

  // Flutter (cloud_auth_web.dart) legge stringhe JSON, non oggetti.
  function comeJson(funzione) {
    return function () {
      return Promise.resolve(funzione.apply(null, arguments)).then((valore) =>
        JSON.stringify(valore === undefined ? null : valore),
      );
    };
  }

  window.compleanniAuthStato = comeJson(stato);
  window.compleanniAuthAccediGoogle = comeJson(accediGoogle);
  window.compleanniAuthRegistra = comeJson(registra);
  window.compleanniAuthAccediEmail = comeJson(accediEmail);
  window.compleanniAuthEsci = comeJson(esci);
  window.compleanniAuthScarica = comeJson(scarica);
  window.compleanniAuthSalva = comeJson(salva);
})();
