import test from 'node:test';
import assert from 'node:assert/strict';

import worker, { _test } from '../src/worker.js';
import { bytesToB64u } from '../src/push.js';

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

async function chiaviVapid() {
  const coppia = await crypto.subtle.generateKey(
    { name: 'ECDSA', namedCurve: 'P-256' },
    true,
    ['sign', 'verify'],
  );
  const pub = new Uint8Array(await crypto.subtle.exportKey('raw', coppia.publicKey));
  const jwk = await crypto.subtle.exportKey('jwk', coppia.privateKey);
  return {
    VAPID_PUBLIC_KEY: bytesToB64u(pub),
    VAPID_PRIVATE_KEY: jwk.d,
    VAPID_SUBJECT: 'mailto:test@example.com',
    ORIGINE_CONSENTITA: 'https://ameerspamm.github.io',
  };
}

async function iscrizioneFinta() {
  const coppia = await crypto.subtle.generateKey(
    { name: 'ECDH', namedCurve: 'P-256' },
    true,
    ['deriveBits'],
  );
  const pub = new Uint8Array(await crypto.subtle.exportKey('raw', coppia.publicKey));
  return {
    endpoint: 'https://web.push.apple.com/test-abc',
    keys: {
      p256dh: bytesToB64u(pub),
      auth: bytesToB64u(crypto.getRandomValues(new Uint8Array(16))),
    },
  };
}

test('salva la sottoscrizione e rifiuta origini non ammesse', async () => {
  const env = { ...(await chiaviVapid()), COMPLEANNI_KV: new KvFinta() };
  const iscrizione = await iscrizioneFinta();

  const rifiutata = await worker.fetch(
    new Request('https://worker.test/iscrivi', {
      method: 'POST',
      headers: {
        Origin: 'https://cattivo.example',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ iscrizione }),
    }),
    env,
  );
  assert.equal(rifiutata.status, 403);

  const ok = await worker.fetch(
    new Request('https://worker.test/iscrivi', {
      method: 'POST',
      headers: {
        Origin: 'https://ameerspamm.github.io',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        iscrizione,
        fuso: 'Europe/Rome',
        compleanni: [
          {
            id: 'benedetta',
            nome: 'Benedetta',
            giorno: 27,
            mese: 1,
            anno: 2011,
            notificaApp: true,
            promemoriaMinuti: 1440,
            oraNotifica: 9,
            minutoNotifica: 0,
          },
          {
            id: 'spento',
            nome: 'Spento',
            giorno: 1,
            mese: 1,
            notificaApp: false,
            promemoriaMinuti: 0,
          },
        ],
      }),
    }),
    env,
  );
  assert.equal(ok.status, 200);
  assert.equal(ok.headers.get('Access-Control-Allow-Origin'), 'https://ameerspamm.github.io');
  const dati = await ok.json();
  assert.equal(dati.ok, true);
  assert.equal(dati.compleanni, 2);

  const elenco = await env.COMPLEANNI_KV.list({ prefix: 'sub:' });
  assert.equal(elenco.keys.length, 1);
});

test('invia la notifica in scadenza una sola volta e la rimuove se 410', async () => {
  const env = { ...(await chiaviVapid()), COMPLEANNI_KV: new KvFinta() };
  const iscrizione = await iscrizioneFinta();
  await worker.fetch(
    new Request('https://worker.test/iscrivi', {
      method: 'POST',
      headers: {
        Origin: 'https://ameerspamm.github.io',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        iscrizione,
        fuso: 'Europe/Rome',
        compleanni: [
          {
            id: 'benedetta',
            nome: 'Benedetta',
            giorno: 27,
            mese: 1,
            anno: 2011,
            notificaApp: true,
            promemoriaMinuti: 1440,
            oraNotifica: 9,
            minutoNotifica: 0,
          },
        ],
      }),
    }),
    env,
  );

  const chiamate = [];
  const fetchOriginale = globalThis.fetch;
  globalThis.fetch = async (url, init) => {
    chiamate.push({ url, init });
    return new Response(null, { status: 201 });
  };
  try {
    // 26 gennaio 2027 08:00 UTC = 09:00 a Roma (1 giorno prima del 27).
    const target = Date.UTC(2027, 0, 26, 8, 0, 0);
    await _test.eseguiControllo(env, target + 1000);
    assert.equal(chiamate.length, 1);
    assert.equal(chiamate[0].url, iscrizione.endpoint);
    assert.match(chiamate[0].init.headers.Authorization, /^vapid t=.+, k=/);
    assert.equal(chiamate[0].init.headers['Content-Encoding'], 'aes128gcm');
    const corpo = chiamate[0].init.body;
    assert.ok(corpo instanceof Uint8Array);
    // Intestazione aes128gcm: salt(16) + rs=4096 + idlen=65 + chiave pubblica(65).
    assert.deepEqual(Array.from(corpo.slice(16, 21)), [0, 0, 16, 0, 65]);
    assert.ok(corpo.length > 86 + 16);

    // Stessa finestra: nessun nuovo invio.
    await _test.eseguiControllo(env, target + 1000);
    assert.equal(chiamate.length, 1);

    // Se il servizio push risponde 410, l'iscrizione viene rimossa.
    for (const chiave of (await env.COMPLEANNI_KV.list({ prefix: 'inviato:' })).keys) {
      await env.COMPLEANNI_KV.delete(chiave.name);
    }
    await env.COMPLEANNI_KV.put('stato:ultima', String(target - 1));
    globalThis.fetch = async () => new Response(null, { status: 410 });
    await _test.eseguiControllo(env, target + 5000);
    const elenco = await env.COMPLEANNI_KV.list({ prefix: 'sub:' });
    assert.equal(elenco.keys.length, 0);
  } finally {
    globalThis.fetch = fetchOriginale;
  }
});
