// Server-only Expo transport. Never accept client recipient IDs or message content.
const EXPO_SEND = 'https://exp.host/--/api/v2/push/send';
const EXPO_RECEIPTS = 'https://exp.host/--/api/v2/push/getReceipts';
const TOKEN = /^(?:ExpoPushToken|ExponentPushToken)\[[A-Za-z0-9_-]+\]$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_BATCH = 10;
const result = (outcome, code = null, ticket = null) => ({ outcome, code, ticket });

async function requestJson(fetcher, url, headers, body, timeoutMs = 8000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetcher(url, {
      method:'POST', headers:{ ...headers, 'Content-Type':'application/json' },
      body:JSON.stringify(body), signal:controller.signal, redirect:'error'
    });
    let json = null, parsed = false;
    try { json = await response.json(); parsed = true; } catch (_) { /* No raw response/logs. */ }
    return { status:response.status, ok:response.ok, json, parsed };
  } finally { clearTimeout(timer); }
}

export function createRpcClient({ url, serviceKey, fetcher = fetch }) {
  return {
    async rpc(name, args) {
      if (!['dsafar_admin_message_push_claim','dsafar_admin_message_push_authorize','dsafar_admin_message_push_finish'].includes(name)) {
        throw Error('RPC not allowed');
      }
      const response = await requestJson(fetcher, url.replace(/\/$/,'') + '/rest/v1/rpc/' + name,
        { apikey:serviceKey, Authorization:'Bearer ' + serviceKey }, args);
      if (!response.ok || !response.parsed) throw Error('Database request failed');
      return response.json;
    }
  };
}

async function sendToExpo(fetcher, accessToken, token) {
  if (typeof token !== 'string' || token.length > 512 || !TOKEN.test(token)) return result('failed','invalid_token');
  try {
    // Deliberately generic: no account ID, name, phone, trip IDs or any private body.
    // The user must open the authenticated in-app inbox.
    const response = await requestJson(fetcher, EXPO_SEND, {Authorization:'Bearer ' + accessToken}, [{
      to:token, title:'D-SAFAR', body:'ऐप में नई सूचना है। खोलकर देखें।',
      channelId:'dsafar-updates', sound:'default',
      data:{dsafarAdminMessage:true}, priority:'high', ttl:604800
    }]);
    if (response.status === 429) return result('retry','rate_limited');
    if (response.status === 401 || response.status === 403) return result('failed','provider_auth');
    if (response.status === 400 || response.status === 413) return result('failed','provider_rejected');
    // A 5xx, timeout or malformed success does not prove that nothing was sent.
    if (!response.ok) return result('unknown','provider_unknown');
    const entries = response.json?.data;
    const ticket = Array.isArray(entries) && entries.length === 1 ? entries[0] : null;
    if (ticket?.status === 'ok' && typeof ticket.id === 'string' && ticket.id.length > 0 && ticket.id.length <= 200) {
      return result('ticketed',null,ticket.id);
    }
    if (ticket?.status === 'error') {
      const code = ticket.details?.error;
      if (code === 'DeviceNotRegistered') return result('failed','device_unregistered');
      if (code === 'MessageRateExceeded') return result('retry','rate_limited');
      if (code === 'InvalidCredentials' || code === 'MismatchSenderId') return result('failed','provider_auth');
      return result('failed','provider_rejected');
    }
    return result('unknown','malformed_response');
  } catch (_) {
    // No retry after a possibly accepted request; avoids duplicate normal notifications.
    return result('unknown','transport_ambiguous');
  }
}

async function checkReceipt(fetcher, accessToken, ticketId) {
  if (typeof ticketId !== 'string' || ticketId.length === 0 || ticketId.length > 200) {
    return result('unknown','malformed_response');
  }
  try {
    const response = await requestJson(fetcher, EXPO_RECEIPTS,
      {Authorization:'Bearer ' + accessToken}, {ids:[ticketId]});
    if (response.status === 429) return result('ticketed','rate_limited');
    // Receipt lookup is safe to repeat; bounded by the database receipt expiry.
    if (!response.ok || !response.json?.data || typeof response.json.data !== 'object') {
      return result('ticketed','receipt_unavailable');
    }
    const receipt = Object.hasOwn(response.json.data,ticketId) ? response.json.data[ticketId] : null;
    if (!receipt) return result('ticketed','receipt_pending');
    if (receipt.status === 'ok') return result('provider_accepted');
    if (receipt.status === 'error') {
      if (receipt.details?.error === 'DeviceNotRegistered') return result('failed','device_unregistered');
      if (['InvalidCredentials','MismatchSenderId'].includes(receipt.details?.error)) return result('failed','provider_auth');
      return result('failed','provider_rejected');
    }
    return result('ticketed','receipt_unavailable');
  } catch (_) { return result('ticketed','receipt_unavailable'); }
}

export async function runAdminMessagePushBatch({ db, accessToken, fetcher = fetch }) {
  if (typeof accessToken !== 'string' || !accessToken.trim()) throw Error('Expo auth required');
  const jobs = await db.rpc('dsafar_admin_message_push_claim',{ p_limit:MAX_BATCH });
  if (!Array.isArray(jobs) || jobs.length > MAX_BATCH) throw Error('Invalid claim response');
  const summary = { claimed:jobs.length, recorded:0, uncertain:0 };
  const seen = new Set();
  await Promise.all(jobs.map(async job => {
    try {
      if (!UUID.test(job?.id ?? '') || !UUID.test(job?.lease_id ?? '') || seen.has(job.id)) throw Error('Invalid lease');
      seen.add(job.id);
      const identity = { p_id:job.id, p_lease:job.lease_id };
      let outcome;
      if (job.kind === 'send') {
        let token;
        try { token = await db.rpc('dsafar_admin_message_push_authorize', identity); }
        catch (_) {
          // No provider request was attempted; retry preflight safely.
          outcome = result('retry','preflight_unavailable');
        }
        if (!outcome) outcome = token === null
          ? result('skipped','not_authorized') : await sendToExpo(fetcher,accessToken,token);
      } else if (job.kind === 'receipt') {
        outcome = await checkReceipt(fetcher,accessToken,job.ticket_id);
      } else throw Error('Invalid job kind');
      const recorded = await db.rpc('dsafar_admin_message_push_finish', {
        ...identity, p_outcome:outcome.outcome, p_ticket:outcome.ticket, p_code:outcome.code
      });
      if (recorded === true) summary.recorded++;
      else summary.uncertain++;
    } catch (_) {
      // Never echo raw errors, tokens, recipient, lease or ticket IDs.
      // Database lease recovery will mark a possibly transmitted send unknown.
      summary.uncertain++;
    }
  }));
  return summary;
}

async function secretMatches(actual, expected) {
  if (typeof actual !== 'string' || actual.length > 4096 || typeof expected !== 'string' || expected.length < 32) return false;
  const encoder = new TextEncoder();
  const [a,b] = await Promise.all([actual,expected].map(v=>crypto.subtle.digest('SHA-256',encoder.encode(v))));
  const x = new Uint8Array(a), y = new Uint8Array(b);
  let diff = 0;
  for (let i=0;i<x.length;i++) diff |= x[i]^y[i];
  return diff === 0;
}
const jsonResponse = (status, body) => new Response(JSON.stringify(body),{
  status, headers:{'Content-Type':'application/json','Cache-Control':'no-store'}
});

export function createAdminMessagePushHandler({ enabled, workerSecret, accessToken, db, fetcher = fetch }) {
  return async req => {
    if (req.method !== 'POST') return jsonResponse(405,{error:'method_not_allowed'});
    if (!enabled || !workerSecret || workerSecret.length < 32 || !accessToken || !db) {
      return jsonResponse(503,{error:'worker_disabled'});
    }
    if (!await secretMatches(req.headers.get('x-dsafar-worker-secret'),workerSecret)) {
      return jsonResponse(401,{error:'unauthorized'});
    }
    // Request body intentionally ignored. It cannot choose recipients, jobs or payloads.
    try {
      const summary = await runAdminMessagePushBatch({db,accessToken,fetcher});
      return jsonResponse(200,summary);
    } catch (_) { return jsonResponse(503,{error:'worker_unavailable'}); }
  };
}
