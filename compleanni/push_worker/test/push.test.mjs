import test from 'node:test';
import assert from 'node:assert/strict';

import {
  b64uToBytes,
  bytesToB64u,
  compleanniInScadenza,
  costruisciJwtVapid,
  costruisciMessaggio,
  criptaPayload,
  istanteDaLocali,
  normalizzaCompleanni,
  partiLocali,
} from '../src/push.js';

// Vettore di prova di RFC 8291, Appendice A.
test('cifra il payload come nel vettore RFC 8291', async () => {
  const asPublic = b64uToBytes(
    'BP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8',
  );
  const asPrivate = b64uToBytes('yfWPiYE-n46HLnH0KqZOF1fJJU3MYrct3AELtAQ-oRw');
  const asKeys = {
    publicKey: await crypto.subtle.importKey(
      'raw',
      asPublic,
      { name: 'ECDH', namedCurve: 'P-256' },
      true,
      [],
    ),
    privateKey: await crypto.subtle.importKey(
      'jwk',
      {
        kty: 'EC',
        crv: 'P-256',
        x: bytesToB64u(asPublic.slice(1, 33)),
        y: bytesToB64u(asPublic.slice(33, 65)),
        d: bytesToB64u(asPrivate),
      },
      { name: 'ECDH', namedCurve: 'P-256' },
      true,
      ['deriveBits'],
    ),
  };

  const uaPublic =
    'BCVxsr7N_eNgVRqvHtD0zTZsEc6-VV-JvLexhqUzORcxaOzi6-AYWXvTBHm4bjyPjs7Vd8pZGH6SRpkNtoIAiw4';
  const auth = 'BTBZMqHH6r4Tts7J_aSIgg';
  const salt = b64uToBytes('DGv6ra1nlYgDCS1FRnbzlw');
  const plaintext = new TextEncoder().encode(
    'When I grow up, I want to be a watermelon',
  );

  const risultato = await criptaPayload(plaintext, uaPublic, auth, {
    asKeys,
    sale: salt,
  });

  const intestazioneAttesa = b64uToBytes(
    'DGv6ra1nlYgDCS1FRnbzlwAAEABBBP4z9KsN6nGRTbVYI_c7VJSPQTBtkgcy27mlmlMoZIIgDll6e3vCYLocInmYWAmS6TlzAC8wEqKK6PBru3jl7A8',
  );
  const cifratoAtteso = b64uToBytes(
    '8pfeW0KbunFT06SuDKoJH9Ql87S1QUrdirN6GcG7sFz1y1sqLgVi1VhjVkHsUoEsbI_0LpXMuGvnzQ',
  );
  const atteso = new Uint8Array(intestazioneAttesa.length + cifratoAtteso.length);
  atteso.set(intestazioneAttesa, 0);
  atteso.set(cifratoAtteso, intestazioneAttesa.length);
  assert.equal(bytesToB64u(risultato), bytesToB64u(atteso));
});

test('calcola il prossimo 27 gennaio alle 09:00 ora di Roma', () => {
  // 27 gennaio 2027 09:00 Europe/Rome = 08:00 UTC.
  const atteso = Date.UTC(2027, 0, 27, 8, 0, 0);
  const calcolato = istanteDaLocali(2027, 1, 27, 9, 0, 'Europe/Rome');
  assert.equal(calcolato, atteso);
  // 27 luglio 2027 09:00 Europe/Rome = 07:00 UTC (ora legale).
  assert.equal(
    istanteDaLocali(2027, 7, 27, 9, 0, 'Europe/Rome'),
    Date.UTC(2027, 6, 27, 7, 0, 0),
  );
});

test('trova il compleanno con 1 giorno di anticipo', () => {
  const compleanni = normalizzaCompleanni([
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
  ]);
  const target = Date.UTC(2027, 0, 26, 8, 0, 0);
  const scaduti = compleanniInScadenza(
    compleanni,
    'Europe/Rome',
    target - 60 * 1000,
    target + 4 * 60 * 1000,
  );
  assert.equal(scaduti.length, 1);
  assert.equal(scaduti[0].giorniPrima, 1);
  assert.equal(scaduti[0].annoEvento, 2027);

  const messaggio = costruisciMessaggio(scaduti[0]);
  assert.match(messaggio.title, /Domani/);
  assert.match(messaggio.body, /un giorno/);

  // Fuori finestra: nessuna notifica.
  assert.equal(
    compleanniInScadenza(
      compleanni,
      'Europe/Rome',
      target + 10 * 60 * 1000,
      target + 15 * 60 * 1000,
    ).length,
    0,
  );
});

test('il giorno stesso calcola gli anni compiuti', () => {
  const compleanni = normalizzaCompleanni([
    {
      id: 'x',
      nome: 'Anna',
      giorno: 20,
      mese: 12,
      anno: 1990,
      notificaApp: true,
      promemoriaMinuti: 0,
      oraNotifica: 9,
      minutoNotifica: 0,
    },
  ]);
  const target = Date.UTC(2026, 11, 20, 8, 0, 0);
  const scaduti = compleanniInScadenza(
    compleanni,
    'Europe/Rome',
    target - 1000,
    target + 1000,
  );
  assert.equal(scaduti.length, 1);
  const messaggio = costruisciMessaggio(scaduti[0]);
  assert.match(messaggio.body, /36 anni/);
});

test('salta i compleanni senza notifica o senza promemoria', () => {
  const compleanni = normalizzaCompleanni([
    {
      id: 'a',
      nome: 'A',
      giorno: 20,
      mese: 12,
      notificaApp: false,
      promemoriaMinuti: 0,
    },
    {
      id: 'b',
      nome: 'B',
      giorno: 20,
      mese: 12,
      notificaApp: true,
      promemoriaMinuti: -1,
    },
  ]);
  const target = Date.UTC(2026, 11, 20, 8, 0, 0);
  assert.equal(
    compleanniInScadenza(compleanni, 'Europe/Rome', target - 1000, target + 1000)
      .length,
    0,
  );
});

test('29 febbraio: negli anni non bisestili vale il 28', () => {
  const compleanni = normalizzaCompleanni([
    {
      id: 'bis',
      nome: 'Bis',
      giorno: 29,
      mese: 2,
      notificaApp: true,
      promemoriaMinuti: 0,
      oraNotifica: 9,
      minutoNotifica: 0,
    },
  ]);
  const target = istanteDaLocali(2027, 2, 28, 9, 0, 'Europe/Rome');
  assert.equal(
    compleanniInScadenza(
      compleanni,
      'Europe/Rome',
      target - 1000,
      target + 1000,
    ).length,
    1,
  );
});

test('genera un JWT VAPID ES256 valido', async () => {
  const coppia = await crypto.subtle.generateKey(
    { name: 'ECDSA', namedCurve: 'P-256' },
    true,
    ['sign', 'verify'],
  );
  const pub = new Uint8Array(await crypto.subtle.exportKey('raw', coppia.publicKey));
  const priv = await crypto.subtle.exportKey('jwk', coppia.privateKey);
  const env = {
    VAPID_PUBLIC_KEY: bytesToB64u(pub),
    VAPID_PRIVATE_KEY: priv.d,
    VAPID_SUBJECT: 'mailto:test@example.com',
  };
  const jwt = await costruisciJwtVapid(
    'https://web.push.apple.com/abc',
    env,
    1700000000,
  );
  const [header, claims, firma] = jwt.split('.');
  const datiHeader = JSON.parse(atob(header.replace(/-/g, '+').replace(/_/g, '/')));
  assert.equal(datiHeader.alg, 'ES256');
  const datiClaims = JSON.parse(
    atob(claims.replace(/-/g, '+').replace(/_/g, '/')),
  );
  assert.equal(datiClaims.aud, 'https://web.push.apple.com');
  assert.equal(datiClaims.sub, 'mailto:test@example.com');
  assert.equal(datiClaims.exp, 1700000000 + 12 * 3600);
  assert.equal(b64uToBytes(firma).length, 64);
});

test('partiLocali converte correttamente l\'ora di Roma', () => {
  const parti = partiLocali(Date.UTC(2027, 6, 27, 7, 0, 0), 'Europe/Rome');
  assert.deepEqual(parti, { anno: 2027, mese: 7, giorno: 27, ora: 9, minuto: 0 });
});
