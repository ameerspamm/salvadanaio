// Worker Cloudflare per le notifiche push e per l'accesso ai compleanni.
//
// - POST /iscrivi  salva sottoscrizione push + elenco compleanni (KV)
// - POST /cancella rimuove una sottoscrizione
// - GET  /salute   controllo che il Worker risponda
// - GET  /config   dati pubblici per il sito (client ID Google)
// - POST /sale, /registra, /accedi-email, /accedi-google, /accedi-google-nativo  account
// - GET/PUT /dati  backup cloud dei compleanni (solo con sessione)
// - Cron ogni 5 minuti: invia le notifiche in scadenza.

import {
  b64uToBytes,
  bytesToB64u,
  compleanniInScadenza,
  costruisciMessaggio,
  inviaPush,
  normalizzaCompleanni,
  normalizzaFuso,
  normalizzaIscrizione,
} from './push.js';
import {
  ITERAZIONI_ACCOUNT,
  bytesB64uValidi,
  costanteUguali,
  creaTokenSessione,
  decodificaJwtPayload,
  normalizzaCompleanniCloud,
  normalizzaEmail,
  sha256Hex,
  validaClaimsGoogle,
  verificaTokenSessione,
} from './account.js';

const PERIODO_MS = 5 * 60 * 1000;
const FINESTRA_MASSIMA_MS = 6 * 60 * 60 * 1000;

function origineConsentita(request, env) {
  const origine = request.headers.get('Origin') || '';
  if (!origine) {
    return null;
  }
  const consentite = String(env.ORIGINE_CONSENTITA || '')
    .split(',')
    .map((voce) => voce.trim())
    .filter(Boolean);
  if (consentite.includes('*') || consentite.includes(origine)) {
    return origine;
  }
  return null;
}

function rispostaJson(dati, stato, origine) {
  const headers = {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  };
  if (origine) {
    headers['Access-Control-Allow-Origin'] = origine;
    headers['Vary'] = 'Origin';
  }
  return new Response(JSON.stringify(dati), { status: stato, headers });
}

async function improntaEndpoint(endpoint) {
  const dati = new TextEncoder().encode(endpoint);
  const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', dati));
  return Array.from(hash, (b) => b.toString(16).padStart(2, '0')).join('');
}

async function eseguiControllo(env, adesso) {
  const kv = env.COMPLEANNI_KV;
  if (!kv) {
    return;
  }

  const ultimaTesto = await kv.get('stato:ultima');
  const ultima = ultimaTesto ? Number(ultimaTesto) : NaN;
  const inizio =
    Number.isFinite(ultima) &&
    ultima < adesso &&
    adesso - ultima <= FINESTRA_MASSIMA_MS
      ? ultima
      : adesso - PERIODO_MS;

  let cursore;
  do {
    const elenco = await kv.list({ prefix: 'sub:', cursor: cursore });
    for (const chiave of elenco.keys) {
      try {
        await elaboraIscrizione(env, chiave.name, inizio, adesso);
      } catch (errore) {
        console.error('Errore iscrizione', chiave.name.slice(0, 12), String(errore));
      }
    }
    cursore = elenco.list_complete ? null : elenco.cursor;
  } while (cursore);

  await kv.put('stato:ultima', String(adesso));
}

async function elaboraIscrizione(env, chiave, inizio, adesso) {
  const kv = env.COMPLEANNI_KV;
  let record;
  try {
    record = JSON.parse((await kv.get(chiave)) || 'null');
  } catch (_errore) {
    return;
  }
  if (!record || !record.iscrizione || !Array.isArray(record.compleanni)) {
    await kv.delete(chiave);
    return;
  }

  const scaduti = compleanniInScadenza(
    normalizzaCompleanni(record.compleanni),
    normalizzaFuso(record.fuso),
    inizio,
    adesso,
  );
  const hash = chiave.slice(4);

  for (const voce of scaduti) {
    const segno = `inviato:${hash}:${voce.compleanno.id}:${voce.target}`;
    if (await kv.get(segno)) {
      continue;
    }
    let stato;
    try {
      stato = await inviaPush(
        record.iscrizione,
        costruisciMessaggio(voce),
        env,
      );
    } catch (errore) {
      console.error('Invio non riuscito', voce.compleanno.id, String(errore));
      continue;
    }
    if (stato === 404 || stato === 410) {
      await kv.delete(chiave);
      return;
    }
    if (stato >= 200 && stato < 300) {
      await kv.put(segno, String(adesso), { expirationTtl: 40 * 24 * 3600 });
    } else {
      console.error('Push rifiutata', stato, voce.compleanno.id);
    }
  }
}

async function leggiCorpoJson(request) {
  try {
    const corpo = await request.json();
    if (corpo && typeof corpo === 'object' && !Array.isArray(corpo)) {
      return corpo;
    }
  } catch (_errore) {
    // Corpo non JSON.
  }
  return null;
}

async function leggiJson(kv, chiave) {
  try {
    const testo = await kv.get(chiave);
    return testo ? JSON.parse(testo) : null;
  } catch (_errore) {
    return null;
  }
}

async function sessioneDaRequest(request, env) {
  const intestazione = request.headers.get('Authorization') || '';
  const trovato = /^Bearer\s+([A-Za-z0-9._-]{20,4096})$/.exec(intestazione);
  if (!trovato) {
    return null;
  }
  return verificaTokenSessione(trovato[1], env.SESSIONE_SEGRETO);
}

async function uidEmail(email) {
  return `e:${await sha256Hex(email)}`;
}

async function rispostaAccesso(env, utente, origine) {
  if (!env.SESSIONE_SEGRETO) {
    return rispostaJson({ ok: false, errore: 'config' }, 500, origine);
  }
  const token = await creaTokenSessione(utente, env.SESSIONE_SEGRETO);
  return rispostaJson(
    {
      ok: true,
      token,
      utente: { email: utente.email, fornitore: utente.fornitore },
    },
    200,
    origine,
  );
}

async function gestisciSale(request, env, origine) {
  const corpo = await leggiCorpoJson(request);
  if (!corpo) {
    return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
  }
  const email = normalizzaEmail(corpo.email);
  if (!email) {
    return rispostaJson({ ok: false, errore: 'email' }, 400, origine);
  }
  const utente = await leggiJson(
    env.COMPLEANNI_KV,
    `utente:${await uidEmail(email)}`,
  );
  if (
    utente &&
    typeof utente.sale === 'string' &&
    Number.isInteger(utente.iterazioni)
  ) {
    return rispostaJson(
      { ok: true, sale: utente.sale, iterazioni: utente.iterazioni },
      200,
      origine,
    );
  }
  // Sale finto ma stabile: non rivela se l'email è già registrata.
  const impronta = new Uint8Array(
    await crypto.subtle.digest(
      'SHA-256',
      new TextEncoder().encode(`compleanni.sale:${email}`),
    ),
  );
  return rispostaJson(
    {
      ok: true,
      sale: bytesToB64u(impronta.slice(0, 16)),
      iterazioni: ITERAZIONI_ACCOUNT,
    },
    200,
    origine,
  );
}

async function gestisciRegistra(request, env, origine) {
  const corpo = await leggiCorpoJson(request);
  if (!corpo) {
    return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
  }
  const email = normalizzaEmail(corpo.email);
  if (!email) {
    return rispostaJson({ ok: false, errore: 'email' }, 400, origine);
  }
  const sale = corpo.sale;
  const verifier = corpo.verifier;
  const iterazioni = Number(corpo.iterazioni);
  if (
    !bytesB64uValidi(sale, 16) ||
    !bytesB64uValidi(verifier, 32) ||
    !Number.isInteger(iterazioni) ||
    iterazioni < 100000 ||
    iterazioni > 1000000
  ) {
    return rispostaJson({ ok: false, errore: 'richiesta' }, 400, origine);
  }
  const uid = await uidEmail(email);
  const esistente = await leggiJson(env.COMPLEANNI_KV, `utente:${uid}`);
  if (esistente) {
    return rispostaJson({ ok: false, errore: 'esiste' }, 409, origine);
  }
  const utente = {
    uid,
    email,
    fornitore: 'email',
    sale,
    verifier,
    iterazioni,
    creato: Date.now(),
  };
  await env.COMPLEANNI_KV.put(`utente:${uid}`, JSON.stringify(utente));
  return rispostaAccesso(env, utente, origine);
}

async function gestisciAccediEmail(request, env, origine) {
  const corpo = await leggiCorpoJson(request);
  if (!corpo) {
    return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
  }
  const email = normalizzaEmail(corpo.email);
  const verifier = corpo.verifier;
  if (!email || !bytesB64uValidi(verifier, 32)) {
    return rispostaJson({ ok: false, errore: 'credenziali' }, 401, origine);
  }
  const utente = await leggiJson(
    env.COMPLEANNI_KV,
    `utente:${await uidEmail(email)}`,
  );
  if (
    !utente ||
    typeof utente.verifier !== 'string' ||
    !costanteUguali(utente.verifier, verifier)
  ) {
    return rispostaJson({ ok: false, errore: 'credenziali' }, 401, origine);
  }
  return rispostaAccesso(env, utente, origine);
}

async function gestisciAccediGoogle(request, env, origine) {
  if (
    !env.GOOGLE_CLIENT_ID ||
    !env.GOOGLE_CLIENT_SECRET ||
    !env.URL_SITO
  ) {
    return rispostaJson(
      { ok: false, errore: 'google-non-configurato' },
      503,
      origine,
    );
  }
  const corpo = await leggiCorpoJson(request);
  if (!corpo) {
    return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
  }
  const codice = typeof corpo.codice === 'string' ? corpo.codice.trim() : '';
  if (!codice || codice.length > 4096) {
    return rispostaJson({ ok: false, errore: 'richiesta' }, 400, origine);
  }

  let rispostaToken;
  try {
    rispostaToken = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        code: codice,
        client_id: env.GOOGLE_CLIENT_ID,
        client_secret: env.GOOGLE_CLIENT_SECRET,
        redirect_uri: env.URL_SITO,
        grant_type: 'authorization_code',
      }).toString(),
    });
  } catch (_errore) {
    return rispostaJson({ ok: false, errore: 'google' }, 502, origine);
  }
  if (!rispostaToken.ok) {
    return rispostaJson({ ok: false, errore: 'google' }, 401, origine);
  }
  let datiToken;
  try {
    datiToken = await rispostaToken.json();
  } catch (_errore) {
    datiToken = null;
  }
  const claims = validaClaimsGoogle(
    decodificaJwtPayload(datiToken ? datiToken.id_token : null),
    env.GOOGLE_CLIENT_ID,
    Date.now(),
  );
  if (!claims) {
    return rispostaJson({ ok: false, errore: 'google' }, 401, origine);
  }

  const uid = `g:${await sha256Hex(`google:${claims.sub}`)}`;
  let utente = await leggiJson(env.COMPLEANNI_KV, `utente:${uid}`);
  if (!utente) {
    utente = {
      uid,
      email: claims.email,
      fornitore: 'google',
      googleSub: claims.sub,
      creato: Date.now(),
    };
    await env.COMPLEANNI_KV.put(`utente:${uid}`, JSON.stringify(utente));
  }
  return rispostaAccesso(env, utente, origine);
}

// Accesso con Google dall'app Android/iOS: l'app manda l'id_token ottenuto da
// Google e il Worker lo verifica con l'endpoint tokeninfo di Google.
async function gestisciAccediGoogleNativo(request, env, origine) {
  const clientIdWeb = String(env.GOOGLE_CLIENT_ID || '').trim();
  const aggiuntivi = String(env.GOOGLE_CLIENT_IDS_NATIVO || '')
    .split(',')
    .map((voce) => voce.trim())
    .filter(Boolean);
  const consentiti = clientIdWeb ? [clientIdWeb, ...aggiuntivi] : aggiuntivi;
  if (consentiti.length === 0) {
    return rispostaJson(
      { ok: false, errore: 'google-non-configurato' },
      503,
      origine,
    );
  }
  const corpo = await leggiCorpoJson(request);
  if (!corpo) {
    return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
  }
  const idToken = typeof corpo.idToken === 'string' ? corpo.idToken.trim() : '';
  if (!idToken || idToken.length > 4096) {
    return rispostaJson({ ok: false, errore: 'richiesta' }, 400, origine);
  }

  let rispostaInfo;
  try {
    rispostaInfo = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`,
    );
  } catch (_errore) {
    return rispostaJson({ ok: false, errore: 'google' }, 502, origine);
  }
  if (!rispostaInfo.ok) {
    return rispostaJson({ ok: false, errore: 'google' }, 401, origine);
  }
  let datiInfo;
  try {
    datiInfo = await rispostaInfo.json();
  } catch (_errore) {
    datiInfo = null;
  }
  if (!datiInfo || typeof datiInfo !== 'object') {
    return rispostaJson({ ok: false, errore: 'google' }, 401, origine);
  }
  const pubblico = String(datiInfo.aud ?? '');
  if (!consentiti.includes(pubblico)) {
    return rispostaJson({ ok: false, errore: 'google' }, 401, origine);
  }
  const claims = validaClaimsGoogle(datiInfo, pubblico, Date.now());
  if (!claims) {
    return rispostaJson({ ok: false, errore: 'google' }, 401, origine);
  }

  const uid = `g:${await sha256Hex(`google:${claims.sub}`)}`;
  let utente = await leggiJson(env.COMPLEANNI_KV, `utente:${uid}`);
  if (!utente) {
    utente = {
      uid,
      email: claims.email,
      fornitore: 'google',
      googleSub: claims.sub,
      creato: Date.now(),
    };
    await env.COMPLEANNI_KV.put(`utente:${uid}`, JSON.stringify(utente));
  }
  return rispostaAccesso(env, utente, origine);
}

export default {
  async fetch(request, env) {
    const origine = origineConsentita(request, env);
    const url = new URL(request.url);

    if (request.method === 'OPTIONS') {
      const headers = {};
      if (origine) {
        headers['Access-Control-Allow-Origin'] = origine;
        headers['Access-Control-Allow-Methods'] = 'GET, POST, PUT, OPTIONS';
        headers['Access-Control-Allow-Headers'] = 'Content-Type, Authorization';
        headers['Access-Control-Max-Age'] = '86400';
        headers['Vary'] = 'Origin';
      }
      return new Response(null, { status: 204, headers });
    }

    if (request.method === 'GET' && url.pathname === '/salute') {
      return rispostaJson({ ok: true }, 200, origine);
    }

    if (request.method === 'GET' && url.pathname === '/config') {
      return rispostaJson(
        {
          ok: true,
          googleClientId: env.GOOGLE_CLIENT_ID || '',
          googleClientIdIos: env.GOOGLE_CLIENT_ID_IOS || '',
        },
        200,
        origine || '*',
      );
    }

    if (!origine) {
      return rispostaJson({ ok: false, errore: 'origine' }, 403, null);
    }
    if (!env.COMPLEANNI_KV) {
      return rispostaJson({ ok: false, errore: 'storage' }, 500, origine);
    }

    if (url.pathname === '/me' && request.method === 'GET') {
      const sessione = await sessioneDaRequest(request, env);
      if (!sessione) {
        return rispostaJson({ ok: false, errore: 'sessione' }, 401, origine);
      }
      return rispostaJson(
        {
          ok: true,
          utente: {
            email: sessione.email,
            fornitore: sessione.fornitore || 'email',
          },
        },
        200,
        origine,
      );
    }

    if (url.pathname === '/dati' && request.method === 'GET') {
      const sessione = await sessioneDaRequest(request, env);
      if (!sessione) {
        return rispostaJson({ ok: false, errore: 'sessione' }, 401, origine);
      }
      const record = await leggiJson(env.COMPLEANNI_KV, `dati:${sessione.uid}`);
      const compleanni =
        record && Array.isArray(record.compleanni) ? record.compleanni : [];
      return rispostaJson(
        {
          ok: true,
          compleanni,
          aggiornato: record && record.aggiornato ? record.aggiornato : 0,
        },
        200,
        origine,
      );
    }

    if (url.pathname === '/dati' && request.method === 'PUT') {
      const sessione = await sessioneDaRequest(request, env);
      if (!sessione) {
        return rispostaJson({ ok: false, errore: 'sessione' }, 401, origine);
      }
      const corpo = await leggiCorpoJson(request);
      if (!corpo || !Array.isArray(corpo.compleanni)) {
        return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
      }
      const compleanni = normalizzaCompleanniCloud(corpo.compleanni);
      const aggiornato = Date.now();
      await env.COMPLEANNI_KV.put(
        `dati:${sessione.uid}`,
        JSON.stringify({ compleanni, aggiornato }),
      );
      return rispostaJson(
        { ok: true, aggiornato, compleanni: compleanni.length },
        200,
        origine,
      );
    }

    if (request.method === 'POST') {
      if (url.pathname === '/sale') {
        return gestisciSale(request, env, origine);
      }
      if (url.pathname === '/registra') {
        return gestisciRegistra(request, env, origine);
      }
      if (url.pathname === '/accedi-email') {
        return gestisciAccediEmail(request, env, origine);
      }
      if (url.pathname === '/accedi-google') {
        return gestisciAccediGoogle(request, env, origine);
      }
      if (url.pathname === '/accedi-google-nativo') {
        return gestisciAccediGoogleNativo(request, env, origine);
      }
    }

    if (request.method !== 'POST') {
      return rispostaJson({ ok: false, errore: 'metodo' }, 405, origine);
    }
    if (url.pathname !== '/iscrivi' && url.pathname !== '/cancella') {
      return rispostaJson({ ok: false, errore: 'percorso' }, 404, origine);
    }

    const corpo = await leggiCorpoJson(request);
    if (!corpo) {
      return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
    }

    const iscrizione = normalizzaIscrizione(corpo.iscrizione);
    if (!iscrizione) {
      return rispostaJson({ ok: false, errore: 'iscrizione' }, 400, origine);
    }

    const hash = await improntaEndpoint(iscrizione.endpoint);

    if (url.pathname === '/cancella') {
      await env.COMPLEANNI_KV.delete(`sub:${hash}`);
      return rispostaJson({ ok: true }, 200, origine);
    }

    const compleanni = normalizzaCompleanni(corpo.compleanni);
    const fuso = normalizzaFuso(corpo.fuso);
    await env.COMPLEANNI_KV.put(
      `sub:${hash}`,
      JSON.stringify({
        iscrizione,
        compleanni,
        fuso,
        aggiornato: Date.now(),
      }),
    );
    return rispostaJson({ ok: true, compleanni: compleanni.length }, 200, origine);
  },

  async scheduled(event, env, ctx) {
    ctx.waitUntil(eseguiControllo(env, Date.now()));
  },
};

// Esportati per i test locali.
export const _test = {
  eseguiControllo,
  b64uToBytes,
};
