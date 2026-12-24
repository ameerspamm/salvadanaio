// Account e backup cloud dei compleanni.
//
// - Email e password: il browser calcola PBKDF2 e manda solo il verifier.
// - Google: il Worker scambia il codice OAuth e controlla l'id_token.
// - Sessione: token firmato HMAC-SHA256 (nessuna sessione da salvare in KV).
//
// Nessuna dipendenza npm: Web Crypto disponibile in Cloudflare Workers e Node.

import { b64uToBytes, bytesToB64u } from './push.js';

const encoder = new TextEncoder();
const decoder = new TextDecoder();

export const ITERAZIONI_ACCOUNT = 210000;
const DURATA_SESSIONE_SECONDI = 180 * 24 * 60 * 60;

/** Normalizza l'email; restituisce '' se non è valida. */
export function normalizzaEmail(valore) {
  if (typeof valore !== 'string') {
    return '';
  }
  const email = valore.trim().toLowerCase();
  if (email.length < 3 || email.length > 254) {
    return '';
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return '';
  }
  return email;
}

export async function sha256Hex(testo) {
  const hash = new Uint8Array(
    await crypto.subtle.digest('SHA-256', encoder.encode(String(testo))),
  );
  return Array.from(hash, (b) => b.toString(16).padStart(2, '0')).join('');
}

/** Vero se il testo è base64url senza padding e ha la lunghezza in byte attesa. */
export function bytesB64uValidi(testo, lunghezzaAttesa) {
  if (
    typeof testo !== 'string' ||
    testo.length === 0 ||
    testo.length > 2048 ||
    !/^[A-Za-z0-9_-]+$/.test(testo)
  ) {
    return false;
  }
  try {
    return b64uToBytes(testo).length === lunghezzaAttesa;
  } catch (_errore) {
    return false;
  }
}

/** Confronto a tempo costante per stringhe. */
export function costanteUguali(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) {
    return false;
  }
  let differenza = 0;
  for (let i = 0; i < a.length; i++) {
    differenza |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return differenza === 0;
}

/** Token di sessione: base64url(payload).base64url(HMAC-SHA256). */
export async function creaTokenSessione(utente, segreto, adessoMs = Date.now()) {
  if (!segreto) {
    throw new Error('Segreto di sessione mancante');
  }
  const payload = {
    uid: utente.uid,
    email: utente.email,
    fornitore: utente.fornitore,
    id: bytesToB64u(crypto.getRandomValues(new Uint8Array(12))),
    scadenza: Math.floor(adessoMs / 1000) + DURATA_SESSIONE_SECONDI,
  };
  const corpo = bytesToB64u(encoder.encode(JSON.stringify(payload)));
  const chiave = await crypto.subtle.importKey(
    'raw',
    encoder.encode(segreto),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const firma = new Uint8Array(
    await crypto.subtle.sign('HMAC', chiave, encoder.encode(corpo)),
  );
  return `${corpo}.${bytesToB64u(firma)}`;
}

/** Verifica firma e scadenza del token; restituisce il payload o null. */
export async function verificaTokenSessione(token, segreto, adessoMs = Date.now()) {
  if (typeof token !== 'string' || !segreto) {
    return null;
  }
  const parti = token.split('.');
  if (parti.length !== 2) {
    return null;
  }
  const [corpo, firmaTesto] = parti;
  if (!bytesB64uValidi(firmaTesto, 32)) {
    return null;
  }
  let valida = false;
  try {
    const chiave = await crypto.subtle.importKey(
      'raw',
      encoder.encode(segreto),
      { name: 'HMAC', hash: 'SHA-256' },
      false,
      ['verify'],
    );
    valida = await crypto.subtle.verify(
      'HMAC',
      chiave,
      b64uToBytes(firmaTesto),
      encoder.encode(corpo),
    );
  } catch (_errore) {
    return null;
  }
  if (!valida) {
    return null;
  }
  try {
    const payload = JSON.parse(decoder.decode(b64uToBytes(corpo)));
    if (
      !payload ||
      typeof payload.uid !== 'string' ||
      typeof payload.email !== 'string' ||
      !Number.isFinite(payload.scadenza) ||
      payload.scadenza * 1000 <= adessoMs
    ) {
      return null;
    }
    return payload;
  } catch (_errore) {
    return null;
  }
}

/** Legge il payload di un JWT senza verificarne la firma. */
export function decodificaJwtPayload(jwt) {
  if (typeof jwt !== 'string') {
    return null;
  }
  const parti = jwt.split('.');
  if (parti.length < 2) {
    return null;
  }
  try {
    return JSON.parse(decoder.decode(b64uToBytes(parti[1])));
  } catch (_errore) {
    return null;
  }
}

/**
 * Controlla i dati essenziali dell'id_token Google.
 * L'id_token arriva direttamente dall'endpoint token di Google (via TLS).
 */
export function validaClaimsGoogle(payload, clientId, adessoMs = Date.now()) {
  if (!payload || typeof payload !== 'object' || !clientId) {
    return null;
  }
  if (String(payload.aud ?? '') !== clientId) {
    return null;
  }
  const emittente = String(payload.iss ?? '');
  if (
    emittente !== 'https://accounts.google.com' &&
    emittente !== 'accounts.google.com'
  ) {
    return null;
  }
  const scadenza = Number(payload.exp);
  if (!Number.isFinite(scadenza) || scadenza * 1000 <= adessoMs) {
    return null;
  }
  const verificata =
    payload.email_verified === true || payload.email_verified === 'true';
  const email = normalizzaEmail(payload.email);
  if (!verificata || !email || typeof payload.sub !== 'string' || !payload.sub) {
    return null;
  }
  return { sub: payload.sub, email };
}

/**
 * Normalizza i compleanni da salvare nel cloud.
 * calendarId ed eventId sono locali del telefono e non vengono salvati.
 */
export function normalizzaCompleanniCloud(valore) {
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
    const id =
      String(voce.id ?? '').trim().slice(0, 80) || `${giorno}-${mese}-${nome}`;
    const anno = Number(voce.anno);
    const promemoria = Number(voce.promemoriaMinuti);
    const ora = Number(voce.oraNotifica);
    const minuto = Number(voce.minutoNotifica);
    risultato.push({
      id,
      nome,
      giorno,
      mese,
      anno: Number.isInteger(anno) && anno >= 1800 && anno <= 2100 ? anno : null,
      note: String(voce.note ?? '').slice(0, 500),
      promemoriaMinuti:
        Number.isFinite(promemoria) && promemoria >= 0 && promemoria <= 60000
          ? Math.round(promemoria)
          : -1,
      notificaApp: voce.notificaApp === true,
      oraNotifica: Number.isInteger(ora) && ora >= 0 && ora <= 23 ? ora : 9,
      minutoNotifica:
        Number.isInteger(minuto) && minuto >= 0 && minuto <= 59 ? minuto : 0,
    });
  }
  return risultato;
}
