import test from 'node:test';
import assert from 'node:assert/strict';

import worker from '../src/worker.js';
import { bytesToB64u } from '../src/push.js';

const ORIGINE = 'https://ameerspamm.github.io';
const URL_SITO = 'https://ameerspamm.github.io/salvadanaio/';

class KvFinta {
  constructor() {
    this.mappa = new Map();
  }
  async get(chiave) {
    return this.mappa.has(chiave) ? this.mappa.get(chiave) : null;
  }
  async put(chiave, valore) {
    this.mappa.set(chiave, String(valore));
  }
  async delete(chiave) {
    this.mappa.delete(chiave);
  }
  async list({ prefix = '' } = {}) {
    const keys = [...this.mappa.keys()]
      .filter((nome) => nome.startsWith(prefix))
      .sort()
      .map((name) => ({ name }));
    return { keys, list_complete: true };
  }
}

function ambiente(extra = {}) {
  return {
    COMPLEANNI_KV: new KvFinta(),
    ORIGINE_CONSENTITA: ORIGINE,
    SESSIONE_SEGRETO: 'segreto-di-prova-0123456789abcdef',
    URL_SITO,
    GOOGLE_CLIENT_ID: '',
    ...extra,
  };
}

function richiesta(percorso, opzioni = {}) {
  const headers = { Origin: ORIGINE, ...(opzioni.headers || {}) };
  return new Request(`https://worker.test${percorso}`, {
    ...opzioni,
    headers,
  });
}

function json(percorso, corpo, opzioni = {}) {
  return richiesta(percorso, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(opzioni.headers || {}) },
    body: JSON.stringify(corpo),
    ...opzioni,
  });
}

const VERIFIER = bytesToB64u(crypto.getRandomValues(new Uint8Array(32)));

test('registra, accede e salva i compleanni nel cloud', async () => {
  const env = ambiente();

  const sale = await worker.fetch(
    json('/sale', { email: 'Test@Example.com' }),
    env,
  );
  assert.equal(sale.status, 200);
  const datiSale = await sale.json();
  assert.equal(typeof datiSale.sale, 'string');
  assert.equal(datiSale.iterazioni, 210000);
  const saleUsato = datiSale.sale;

  const registra = await worker.fetch(
    json('/registra', {
      email: 'test@example.com',
      sale: saleUsato,
      verifier: VERIFIER,
      iterazioni: 210000,
    }),
    env,
  );
  assert.equal(registra.status, 200);
  const datiRegistra = await registra.json();
  assert.equal(datiRegistra.ok, true);
  assert.equal(datiRegistra.utente.email, 'test@example.com');
  assert.equal(datiRegistra.utente.fornitore, 'email');
  assert.ok(datiRegistra.token);

  const doppia = await worker.fetch(
    json('/registra', {
      email: 'test@example.com',
      sale: saleUsato,
      verifier: VERIFIER,
      iterazioni: 210000,
    }),
    env,
  );
  assert.equal(doppia.status, 409);
  assert.equal((await doppia.json()).errore, 'esiste');

  const sbagliata = await worker.fetch(
    json('/accedi-email', {
      email: 'test@example.com',
      verifier: bytesToB64u(crypto.getRandomValues(new Uint8Array(32))),
    }),
    env,
  );
  assert.equal(sbagliata.status, 401);
  assert.equal((await sbagliata.json()).errore, 'credenziali');

  const accesso = await worker.fetch(
    json('/accedi-email', {
      email: 'test@example.com',
      verifier: VERIFIER,
    }),
    env,
  );
  assert.equal(accesso.status, 200);
  const datiAccesso = await accesso.json();
  const token = datiAccesso.token;
  assert.ok(token);

  const me = await worker.fetch(
    richiesta('/me', { headers: { Authorization: `Bearer ${token}` } }),
    env,
  );
  assert.equal(me.status, 200);
  assert.equal((await me.json()).utente.email, 'test@example.com');

  const salva = await worker.fetch(
    richiesta('/dati', {
      method: 'PUT',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        compleanni: [
          {
            id: 'anna',
            nome: 'Anna',
            giorno: 20,
            mese: 12,
            anno: 1990,
            note: 'Torta al cioccolato',
            promemoriaMinuti: 1440,
            notificaApp: true,
            oraNotifica: 9,
            minutoNotifica: 0,
            calendarId: 'calendario-locale',
            eventId: 'evento-locale',
          },
        ],
      }),
    }),
    env,
  );
  assert.equal(salva.status, 200);
  const datiSalva = await salva.json();
  assert.equal(datiSalva.compleanni, 1);

  const leggi = await worker.fetch(
    richiesta('/dati', { headers: { Authorization: `Bearer ${token}` } }),
    env,
  );
  assert.equal(leggi.status, 200);
  const dati = await leggi.json();
  assert.equal(dati.compleanni.length, 1);
  assert.equal(dati.compleanni[0].note, 'Torta al cioccolato');
  assert.equal(dati.compleanni[0].calendarId, undefined);
  assert.equal(dati.compleanni[0].eventId, undefined);

  const senzaToken = await worker.fetch(richiesta('/dati'), env);
  assert.equal(senzaToken.status, 401);
  assert.equal((await senzaToken.json()).errore, 'sessione');

  const manomesso = await worker.fetch(
    richiesta('/me', {
      headers: { Authorization: `Bearer ${token.slice(0, -2)}xx` },
    }),
    env,
  );
  assert.equal(manomesso.status, 401);

  const preflight = await worker.fetch(
    richiesta('/dati', { method: 'OPTIONS' }),
    env,
  );
  assert.equal(preflight.status, 204);
  assert.match(
    preflight.headers.get('Access-Control-Allow-Headers'),
    /Authorization/,
  );
  assert.match(preflight.headers.get('Access-Control-Allow-Methods'), /PUT/);
});

test('accede con Google, verificando il codice e i dati del token', async () => {
  const env = ambiente({
    GOOGLE_CLIENT_ID: 'client-id-prova.apps.googleusercontent.com',
    GOOGLE_CLIENT_SECRET: 'segreto-google-prova',
  });

  const creaJwt = (payload) => {
    const testa = bytesToB64u(
      new TextEncoder().encode(JSON.stringify({ alg: 'RS256', typ: 'JWT' })),
    );
    const corpo = bytesToB64u(new TextEncoder().encode(JSON.stringify(payload)));
    return `${testa}.${corpo}.firma`;
  };
  const jwt = creaJwt({
    iss: 'https://accounts.google.com',
    aud: 'client-id-prova.apps.googleusercontent.com',
    exp: Math.floor(Date.now() / 1000) + 3600,
    email: 'gino@gmail.com',
    email_verified: true,
    sub: 'sub-google-123',
  });

  const chiamate = [];
  const fetchOriginale = globalThis.fetch;
  globalThis.fetch = async (url, init) => {
    chiamate.push({ url: String(url), init });
    return new Response(JSON.stringify({ id_token: jwt }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  };

  try {
    const primo = await worker.fetch(
      json('/accedi-google', { codice: 'codice-uno' }),
      env,
    );
    assert.equal(primo.status, 200);
    const datiPrimo = await primo.json();
    assert.equal(datiPrimo.utente.email, 'gino@gmail.com');
    assert.equal(datiPrimo.utente.fornitore, 'google');

    assert.equal(chiamate.length, 1);
    assert.equal(chiamate[0].url, 'https://oauth2.googleapis.com/token');
    const corpo = new URLSearchParams(chiamate[0].init.body);
    assert.equal(corpo.get('code'), 'codice-uno');
    assert.equal(corpo.get('client_id'), env.GOOGLE_CLIENT_ID);
    assert.equal(corpo.get('client_secret'), env.GOOGLE_CLIENT_SECRET);
    assert.equal(corpo.get('redirect_uri'), URL_SITO);
    assert.equal(corpo.get('grant_type'), 'authorization_code');

    const salva = await worker.fetch(
      richiesta('/dati', {
        method: 'PUT',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${datiPrimo.token}`,
        },
        body: JSON.stringify({
          compleanni: [
            { id: 'luca', nome: 'Luca', giorno: 3, mese: 5, anno: 1988 },
          ],
        }),
      }),
      env,
    );
    assert.equal(salva.status, 200);

    const secondo = await worker.fetch(
      json('/accedi-google', { codice: 'codice-due' }),
      env,
    );
    assert.equal(secondo.status, 200);
    const datiSecondo = await secondo.json();
    assert.notEqual(datiSecondo.token, datiPrimo.token);

    const leggi = await worker.fetch(
      richiesta('/dati', {
        headers: { Authorization: `Bearer ${datiSecondo.token}` },
      }),
      env,
    );
    assert.equal(leggi.status, 200);
    assert.equal((await leggi.json()).compleanni[0].nome, 'Luca');

    // Token di un'altra applicazione: rifiutato.
    globalThis.fetch = async () =>
      new Response(
        JSON.stringify({
          id_token: creaJwt({
            iss: 'https://accounts.google.com',
            aud: 'altro-client.apps.googleusercontent.com',
            exp: Math.floor(Date.now() / 1000) + 3600,
            email: 'gino@gmail.com',
            email_verified: true,
            sub: 'sub-google-123',
          }),
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    const altrui = await worker.fetch(
      json('/accedi-google', { codice: 'codice-tre' }),
      env,
    );
    assert.equal(altrui.status, 401);
    assert.equal((await altrui.json()).errore, 'google');
  } finally {
    globalThis.fetch = fetchOriginale;
  }
});

test('risponde google-non-configurato se manca il client ID', async () => {
  const env = ambiente();
  const risposta = await worker.fetch(
    json('/accedi-google', { codice: 'codice' }),
    env,
  );
  assert.equal(risposta.status, 503);
  assert.equal((await risposta.json()).errore, 'google-non-configurato');

  const config = await worker.fetch(richiesta('/config'), env);
  assert.equal(config.status, 200);
  assert.equal((await config.json()).googleClientId, '');
});


test('accede con Google dall\'app nativa, verificando id_token con tokeninfo', async () => {
  const env = ambiente({
    GOOGLE_CLIENT_ID: 'client-id-prova.apps.googleusercontent.com',
  });
  const scadenza = String(Math.floor(Date.now() / 1000) + 3600);
  const chiamate = [];
  const fetchOriginale = globalThis.fetch;
  globalThis.fetch = async (url) => {
    chiamate.push(String(url));
    return new Response(
      JSON.stringify({
        iss: 'https://accounts.google.com',
        aud: 'client-id-prova.apps.googleusercontent.com',
        exp: scadenza,
        email: 'gino@gmail.com',
        email_verified: 'true',
        sub: 'sub-google-123',
      }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  };

  try {
    const risposta = await worker.fetch(
      json('/accedi-google-nativo', { idToken: 'id-token-di-prova' }),
      env,
    );
    assert.equal(risposta.status, 200);
    const dati = await risposta.json();
    assert.equal(dati.ok, true);
    assert.equal(dati.utente.email, 'gino@gmail.com');
    assert.equal(dati.utente.fornitore, 'google');
    assert.ok(dati.token);
    assert.deepEqual(chiamate, [
      'https://oauth2.googleapis.com/tokeninfo?id_token=id-token-di-prova',
    ]);

    // Stesso account Google del sito web: i dati sono condivisi.
    const salva = await worker.fetch(
      richiesta('/dati', {
        method: 'PUT',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${dati.token}`,
        },
        body: JSON.stringify({
          compleanni: [
            { id: 'anna', nome: 'Anna', giorno: 20, mese: 12, anno: 1990 },
          ],
        }),
      }),
      env,
    );
    assert.equal(salva.status, 200);
    const leggi = await worker.fetch(
      richiesta('/dati', { headers: { Authorization: `Bearer ${dati.token}` } }),
      env,
    );
    assert.equal(leggi.status, 200);
    assert.equal((await leggi.json()).compleanni[0].nome, 'Anna');

    // Token di un'altra applicazione: rifiutato.
    globalThis.fetch = async () =>
      new Response(
        JSON.stringify({
          iss: 'https://accounts.google.com',
          aud: 'altro-client.apps.googleusercontent.com',
          exp: scadenza,
          email: 'gino@gmail.com',
          email_verified: 'true',
          sub: 'sub-google-123',
        }),
        { status: 200, headers: { 'Content-Type': 'application/json' } },
      );
    const altrui = await worker.fetch(
      json('/accedi-google-nativo', { idToken: 'id-token-altrui' }),
      env,
    );
    assert.equal(altrui.status, 401);
    assert.equal((await altrui.json()).errore, 'google');

    // Google rifiuta il token.
    globalThis.fetch = async () =>
      new Response('{"error":"invalid_token"}', {
        status: 400,
        headers: { 'Content-Type': 'application/json' },
      });
    const nonValido = await worker.fetch(
      json('/accedi-google-nativo', { idToken: 'token-brutto' }),
      env,
    );
    assert.equal(nonValido.status, 401);
    assert.equal((await nonValido.json()).errore, 'google');

    // Richiesta senza id_token.
    const senzaToken = await worker.fetch(
      json('/accedi-google-nativo', {}),
      env,
    );
    assert.equal(senzaToken.status, 400);
    assert.equal((await senzaToken.json()).errore, 'richiesta');
  } finally {
    globalThis.fetch = fetchOriginale;
  }
});
