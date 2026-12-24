// Web Push con solo Web Crypto (RFC 8291 aes128gcm, RFC 8292 VAPID).
// Nessuna dipendenza npm: gira su Cloudflare Workers, Node 20+ e browser.

const encoder = new TextEncoder();

const INFO_AES = encoder.encode('Content-Encoding: aes128gcm\0');
const INFO_NONCE = encoder.encode('Content-Encoding: nonce\0');
const INFO_WEBPUSH = encoder.encode('WebPush: info\0');

// Dimensione record aes128gcm. I nostri messaggi sono piccoli: un record basta.
const RECORD_SIZE = 4096;

export function b64uToBytes(testo) {
  const pulito = String(testo).replace(/\s+/g, '');
  const b64 = pulito.replace(/-/g, '+').replace(/_/g, '/');
  const pad = b64.length % 4 === 0 ? '' : '='.repeat(4 - (b64.length % 4));
  const bin = atob(b64 + pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    out[i] = bin.charCodeAt(i);
  }
  return out;
}

export function bytesToB64u(bytes) {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) {
    bin += String.fromCharCode(bytes[i]);
  }
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function unisci(...parti) {
  const totale = parti.reduce((somma, parte) => somma + parte.length, 0);
  const out = new Uint8Array(totale);
  let posizione = 0;
  for (const parte of parti) {
    out.set(parte, posizione);
    posizione += parte.length;
  }
  return out;
}

async function hkdfExtract(sale, ikm) {
  const chiave = await crypto.subtle.importKey(
    'raw',
    sale,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  return new Uint8Array(await crypto.subtle.sign('HMAC', chiave, ikm));
}

async function hkdfExpand(prk, info, lunghezza) {
  const chiave = await crypto.subtle.importKey(
    'raw',
    prk,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  let blocco = new Uint8Array(0);
  let output = new Uint8Array(0);
  let contatore = 1;
  while (output.length < lunghezza) {
    const dati = unisci(blocco, info, new Uint8Array([contatore]));
    blocco = new Uint8Array(await crypto.subtle.sign('HMAC', chiave, dati));
    output = unisci(output, blocco);
    contatore++;
  }
  return output.slice(0, lunghezza);
}

/**
 * Cifra il payload per una sottoscrizione push (RFC 8291, aes128gcm).
 * `opzioni.asKeys` e `opzioni.sale` servono solo ai test.
 */
export async function criptaPayload(payload, p256dhB64, authB64, opzioni = {}) {
  const plaintext =
    payload instanceof Uint8Array ? payload : encoder.encode(String(payload));
  const uaPublic = b64uToBytes(p256dhB64);
  const authSecret = b64uToBytes(authB64);
  if (uaPublic.length !== 65) {
    throw new Error('Chiave p256dh non valida');
  }
  if (authSecret.length !== 16) {
    throw new Error('Chiave auth non valida');
  }

  const asKeys =
    opzioni.asKeys ||
    (await crypto.subtle.generateKey(
      { name: 'ECDH', namedCurve: 'P-256' },
      true,
      ['deriveBits'],
    ));
  const asPublic = new Uint8Array(
    await crypto.subtle.exportKey('raw', asKeys.publicKey),
  );
  const salt = opzioni.sale || crypto.getRandomValues(new Uint8Array(16));

  const uaKey = await crypto.subtle.importKey(
    'raw',
    uaPublic,
    { name: 'ECDH', namedCurve: 'P-256' },
    false,
    [],
  );
  const ecdhSecret = new Uint8Array(
    await crypto.subtle.deriveBits(
      { name: 'ECDH', public: uaKey },
      asKeys.privateKey,
      256,
    ),
  );

  const keyInfo = unisci(INFO_WEBPUSH, uaPublic, asPublic);
  const prkKey = await hkdfExtract(authSecret, ecdhSecret);
  const ikm = await hkdfExpand(prkKey, keyInfo, 32);
  const prk = await hkdfExtract(salt, ikm);
  const cek = await hkdfExpand(prk, INFO_AES, 16);
  const nonce = await hkdfExpand(prk, INFO_NONCE, 12);

  const rs = new Uint8Array(4);
  new DataView(rs.buffer).setUint32(0, RECORD_SIZE, false);
  const header = unisci(salt, rs, new Uint8Array([asPublic.length]), asPublic);

  const chiaveAes = await crypto.subtle.importKey(
    'raw',
    cek,
    'AES-GCM',
    false,
    ['encrypt'],
  );
  const conDelimitatore = unisci(plaintext, new Uint8Array([2]));
  const cifrato = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: 'AES-GCM', iv: nonce, tagLength: 128 },
      chiaveAes,
      conDelimitatore,
    ),
  );
  return unisci(header, cifrato);
}

/** Crea il JWT VAPID (ES256) per l'endpoint push indicato. */
export async function costruisciJwtVapid(endpoint, env, adessoSecondi) {
  const now = adessoSecondi ?? Math.floor(Date.now() / 1000);
  const pub = b64uToBytes(env.VAPID_PUBLIC_KEY);
  const priv = b64uToBytes(env.VAPID_PRIVATE_KEY);
  if (pub.length !== 65 || priv.length !== 32) {
    throw new Error('Chiavi VAPID non valide');
  }
  const chiave = await crypto.subtle.importKey(
    'jwk',
    {
      kty: 'EC',
      crv: 'P-256',
      x: bytesToB64u(pub.slice(1, 33)),
      y: bytesToB64u(pub.slice(33, 65)),
      d: bytesToB64u(priv),
    },
    { name: 'ECDSA', namedCurve: 'P-256' },
    false,
    ['sign'],
  );

  const header = bytesToB64u(
    encoder.encode(JSON.stringify({ typ: 'JWT', alg: 'ES256' })),
  );
  const claims = bytesToB64u(
    encoder.encode(
      JSON.stringify({
        aud: new URL(endpoint).origin,
        exp: now + 12 * 3600,
        sub: env.VAPID_SUBJECT,
      }),
    ),
  );
  const daFirmare = `${header}.${claims}`;
  const firma = new Uint8Array(
    await crypto.subtle.sign(
      { name: 'ECDSA', hash: 'SHA-256' },
      chiave,
      encoder.encode(daFirmare),
    ),
  );
  return `${daFirmare}.${bytesToB64u(firma)}`;
}

/** Invia la notifica push. Restituisce lo stato HTTP del servizio push. */
export async function inviaPush(iscrizione, messaggio, env) {
  const corpo = await criptaPayload(
    encoder.encode(JSON.stringify(messaggio)),
    iscrizione.keys.p256dh,
    iscrizione.keys.auth,
  );
  const jwt = await costruisciJwtVapid(iscrizione.endpoint, env);
  const risposta = await fetch(iscrizione.endpoint, {
    method: 'POST',
    headers: {
      Authorization: `vapid t=${jwt}, k=${env.VAPID_PUBLIC_KEY}`,
      'Content-Encoding': 'aes128gcm',
      'Content-Type': 'application/octet-stream',
      TTL: '86400',
      Urgency: 'normal',
    },
    body: corpo,
  });
  return risposta.status;
}

export function normalizzaFuso(fuso) {
  const predefinito = 'Europe/Rome';
  if (typeof fuso !== 'string' || fuso.length > 64) {
    return predefinito;
  }
  try {
    new Intl.DateTimeFormat('en', { timeZone: fuso });
    return fuso;
  } catch (_errore) {
    return predefinito;
  }
}

export function normalizzaIscrizione(valore) {
  if (!valore || typeof valore !== 'object') {
    return null;
  }
  const endpoint = valore.endpoint;
  const chiavi = valore.keys;
  if (
    typeof endpoint !== 'string' ||
    !endpoint.startsWith('https://') ||
    endpoint.length > 2048
  ) {
    return null;
  }
  if (!chiavi || typeof chiavi !== 'object') {
    return null;
  }
  if (typeof chiavi.p256dh !== 'string' || typeof chiavi.auth !== 'string') {
    return null;
  }
  try {
    if (b64uToBytes(chiavi.p256dh).length !== 65) {
      return null;
    }
    if (b64uToBytes(chiavi.auth).length !== 16) {
      return null;
    }
  } catch (_errore) {
    return null;
  }
  return {
    endpoint,
    keys: { p256dh: chiavi.p256dh, auth: chiavi.auth },
  };
}

export function normalizzaCompleanni(valore) {
  if (!Array.isArray(valore)) {
    return [];
  }
  const risultato = [];
  for (const voce of valore.slice(0, 200)) {
    if (!voce || typeof voce !== 'object') {
      continue;
    }
    const nome = String(voce.nome ?? '').trim().slice(0, 80);
    const giorno = Number(voce.giorno);
    const mese = Number(voce.mese);
    if (
      !nome ||
      !Number.isInteger(giorno) ||
      giorno < 1 ||
      giorno > 31 ||
      !Number.isInteger(mese) ||
      mese < 1 ||
      mese > 12
    ) {
      continue;
    }
    const anno = Number(voce.anno);
    const promemoria = Number(voce.promemoriaMinuti);
    const ora = Number(voce.oraNotifica);
    const minuto = Number(voce.minutoNotifica);
    risultato.push({
      id: String(voce.id ?? '').slice(0, 80) || `${giorno}-${mese}-${nome}`,
      nome,
      giorno,
      mese,
      anno: Number.isInteger(anno) && anno >= 1800 && anno <= 2100 ? anno : null,
      notificaApp: voce.notificaApp === true,
      promemoriaMinuti:
        Number.isFinite(promemoria) && promemoria >= 0 && promemoria <= 60000
          ? Math.round(promemoria)
          : -1,
      oraNotifica:
        Number.isInteger(ora) && ora >= 0 && ora <= 23 ? ora : 9,
      minutoNotifica:
        Number.isInteger(minuto) && minuto >= 0 && minuto <= 59 ? minuto : 0,
    });
  }
  return risultato;
}

/** Parti data/ora locali per un istante UTC nel fuso indicato. */
export function partiLocali(istante, fuso) {
  const formato = new Intl.DateTimeFormat('en-CA', {
    timeZone: fuso,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hourCycle: 'h23',
  });
  const parti = {};
  for (const parte of formato.formatToParts(new Date(istante))) {
    parti[parte.type] = parte.value;
  }
  return {
    anno: Number(parti.year),
    mese: Number(parti.month),
    giorno: Number(parti.day),
    ora: Number(parti.hour),
    minuto: Number(parti.minute),
  };
}

/** Istante UTC di una data/ora locale nel fuso indicato. */
export function istanteDaLocali(anno, mese, giorno, ora, minuto, fuso) {
  const voluto = Date.UTC(anno, mese - 1, giorno, ora, minuto, 0);
  let t = voluto;
  for (let i = 0; i < 2; i++) {
    const p = partiLocali(t, fuso);
    const comeUtc = Date.UTC(p.anno, p.mese - 1, p.giorno, p.ora, p.minuto, 0);
    const scarto = comeUtc - t;
    t = voluto - scarto;
  }
  return t;
}

/**
 * Compleanni la cui notifica scade nell'intervallo (inizio, fine] UTC.
 */
export function compleanniInScadenza(compleanni, fuso, inizio, fine) {
  const zona = normalizzaFuso(fuso);
  const annoInizio = partiLocali(inizio, zona).anno;
  const annoFine = partiLocali(fine, zona).anno;
  const anni = [...new Set([annoInizio, annoFine, annoInizio + 1])];
  const risultati = [];

  for (const compleanno of compleanni) {
    if (!compleanno.notificaApp || compleanno.promemoriaMinuti < 0) {
      continue;
    }
    const giorniPrima = Math.round(compleanno.promemoriaMinuti / 1440);
    for (const anno of anni) {
      const ultimoGiorno = new Date(Date.UTC(anno, compleanno.mese, 0)).getUTCDate();
      const giorno = Math.min(compleanno.giorno, ultimoGiorno);
      const dataCompleanno = Date.UTC(anno, compleanno.mese - 1, giorno);
      const dataPromemoria = new Date(dataCompleanno - giorniPrima * 86400000);
      const target = istanteDaLocali(
        dataPromemoria.getUTCFullYear(),
        dataPromemoria.getUTCMonth() + 1,
        dataPromemoria.getUTCDate(),
        compleanno.oraNotifica,
        compleanno.minutoNotifica,
        zona,
      );
      if (target > inizio && target <= fine) {
        risultati.push({
          compleanno,
          target,
          giorniPrima,
          annoEvento: anno,
        });
      }
    }
  }
  return risultati;
}

export function costruisciMessaggio(voce) {
  const { compleanno, giorniPrima, annoEvento } = voce;
  const nome = compleanno.nome;
  if (giorniPrima === 0) {
    const eta = compleanno.anno ? annoEvento - compleanno.anno : null;
    return {
      title: `Oggi è il compleanno di ${nome}`,
      body: eta && eta > 0 ? `${nome} compie ${eta} anni!` : `Auguri a ${nome}!`,
      url: './',
    };
  }
  if (giorniPrima === 1) {
    return {
      title: `Domani è il compleanno di ${nome}`,
      body: `Manca un giorno al compleanno di ${nome}.`,
      url: './',
    };
  }
  return {
    title: `Compleanno di ${nome}`,
    body: `Mancano ${giorniPrima} giorni al compleanno di ${nome}.`,
    url: './',
  };
}
