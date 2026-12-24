// Worker Cloudflare per le notifiche push dei compleanni.
//
// - POST /iscrivi  salva sottoscrizione push + elenco compleanni (KV)
// - POST /cancella rimuove una sottoscrizione
// - GET  /salute   controllo che il Worker risponda
// - Cron ogni 5 minuti: invia le notifiche in scadenza.

import {
  b64uToBytes,
  compleanniInScadenza,
  costruisciMessaggio,
  inviaPush,
  normalizzaCompleanni,
  normalizzaFuso,
  normalizzaIscrizione,
} from './push.js';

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

export default {
  async fetch(request, env) {
    const origine = origineConsentita(request, env);
    const url = new URL(request.url);

    if (request.method === 'OPTIONS') {
      const headers = {};
      if (origine) {
        headers['Access-Control-Allow-Origin'] = origine;
        headers['Access-Control-Allow-Methods'] = 'POST, OPTIONS';
        headers['Access-Control-Allow-Headers'] = 'Content-Type';
        headers['Access-Control-Max-Age'] = '86400';
        headers['Vary'] = 'Origin';
      }
      return new Response(null, { status: 204, headers });
    }

    if (request.method === 'GET' && url.pathname === '/salute') {
      return rispostaJson({ ok: true }, 200, origine);
    }

    if (request.method !== 'POST') {
      return rispostaJson({ ok: false, errore: 'metodo' }, 405, origine);
    }
    if (!origine) {
      return rispostaJson({ ok: false, errore: 'origine' }, 403, null);
    }
    if (url.pathname !== '/iscrivi' && url.pathname !== '/cancella') {
      return rispostaJson({ ok: false, errore: 'percorso' }, 404, origine);
    }

    let corpo;
    try {
      corpo = await request.json();
    } catch (_errore) {
      return rispostaJson({ ok: false, errore: 'json' }, 400, origine);
    }

    const iscrizione = normalizzaIscrizione(corpo ? corpo.iscrizione : null);
    if (!iscrizione) {
      return rispostaJson({ ok: false, errore: 'iscrizione' }, 400, origine);
    }

    if (!env.COMPLEANNI_KV) {
      return rispostaJson({ ok: false, errore: 'storage' }, 500, origine);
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
