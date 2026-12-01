// HelpMe two-user lifecycle against the real backend (REST). Requester = Liam, helpers = Nimali and Kasun, outsider = Maria.
import fs from 'node:fs';
process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0';
const text = fs.readFileSync('C:/Users/RAVI/Desktop/backend solomate/solomate-backend/.env.local-test-accounts', 'utf8').split(String.fromCharCode(13)).join('');
const password = /password\s*:\s*(\S+)/.exec(text.split('TRAVELER\n')[1])[1];
const base = 'https://localhost:7120/api/v1';
const results = [];
const check = (name, ok, extra = '') => { results.push([name, ok]); console.log(ok ? 'PASS' : 'FAIL', name, extra); };
const uuid = () => crypto.randomUUID();

async function login(email) {
  const r = await fetch('https://localhost:7120/api/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) });
  const j = await r.json(); if (r.status !== 200) throw new Error('login ' + email + ' ' + r.status); return j;
}
const who = (u) => async (method, path, body, raw) => {
  const r = await fetch(base + path, { method, headers: { ...(u ? { authorization: `Bearer ${u.accessToken}` } : {}), 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch {}
  return { status: r.status, body: j, text: t };
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const L = await login('demo.liam@example.test');   // requester
const N = await login('demo.nimali@example.test'); // helper
const K = await login('demo.kasun@example.test');  // second helper
const M = await login('demo.maria@example.test');  // outsider
const l = who(L), n = who(N), k = who(K), m = who(M), anon = who(null);

// Seeded demo travelers have no preferences row yet; saving preferences initialises it (HelpMe needs it).
for (const [h, u] of [[l, 'Liam'], [n, 'Nimali'], [k, 'Kasun'], [m, 'Maria']]) {
  const pr = await fetch('https://localhost:7120/api/v1/me/settings/preferences', { method: 'PUT', headers: { authorization: 'Bearer ' + ({ Liam: L, Nimali: N, Kasun: K, Maria: M })[u].accessToken, 'content-type': 'application/json' }, body: JSON.stringify({ preferredLanguageCode: 'en', theme: 'System' }) });
  console.log('init preferences', u, pr.status);
}

// ---- clean slate for the requester: cancel any active request ----
for (const r of ((await l('GET', '/help-requests/mine')).body ?? [])) {
  if (r.status >= 1 && r.status <= 5) { const c = await l('POST', `/help-requests/${r.requestId}/cancel`, { requestId: r.requestId, reason: 'test reset', expectedVersion: r.version, idempotencyKey: uuid() }); console.log('reset cancel', c.status); }
}

// ---- security basics ----
check('anonymous cannot list requests', (await anon('GET', '/help-requests/mine')).status === 401);
check('anonymous cannot read categories', (await anon('GET', '/help/categories')).status === 401);

const cats = (await l('GET', '/help/categories')).body;
const category = cats.categories?.[0] ?? cats[0]; const urgency = cats.urgencies?.[0] ?? 'NORMAL';
console.log('categories', JSON.stringify(cats).slice(0, 200));

// ---- helper setup: helping mode ON, availability at Kandy Lake with consent ----
for (const [h, u] of [[n, 'Nimali'], [k, 'Kasun']]) {
  const mode = (await h('GET', '/helpers/helping-mode')).body;
  if (!mode.enabled) check(`${u} enables helping mode`, (await h('PUT', '/helpers/helping-mode', { enabled: true, expectedVersion: mode.version, idempotencyKey: uuid() })).status === 200);
  const av = (await h('GET', '/helpers/availability')).body;
  const put = await h('PUT', '/helpers/availability', { isAvailable: true, latitude: 7.2931, longitude: 80.6395, locationCapturedAt: new Date().toISOString(), locationSharingConsent: true, expectedVersion: av.version, idempotencyKey: uuid() });
  check(`${u} sets availability`, put.status === 200, String(put.status));
  await h('PUT', '/helpers/skills', { categoryCodes: cats.categories ?? [], idempotencyKey: uuid() });
}

// ---- validation ----
const bad = await l('POST', '/help-requests', { categoryCode: 'NOT_A_CATEGORY', urgency, details: 'x'.repeat(20), locationLabel: 'Kandy city', latitude: 7.2906, longitude: 80.6337, locationCapturedAt: new Date().toISOString(), locationSharingConsent: true, idempotencyKey: uuid() });
check('invalid category rejected', bad.status >= 400 && bad.status < 500, String(bad.status));
const short = await l('POST', '/help-requests', { categoryCode: category, urgency, details: 'short', locationLabel: 'Kandy city', latitude: 7.2906, longitude: 80.6337, locationCapturedAt: new Date().toISOString(), locationSharingConsent: true, idempotencyKey: uuid() });
check('too-short details rejected', short.status >= 400 && short.status < 500, String(short.status));
const noConsent = await l('POST', '/help-requests', { categoryCode: category, urgency, details: 'Need directions to the temple please', locationLabel: 'Kandy city', latitude: 7.2906, longitude: 80.6337, locationCapturedAt: new Date().toISOString(), locationSharingConsent: false, idempotencyKey: uuid() });
check('request without location consent rejected', noConsent.status >= 400 && noConsent.status < 500, String(noConsent.status));

// ---- create ----
const key = uuid();
const body = { categoryCode: category, urgency, details: 'Need directions to the Temple of the Tooth please', locationLabel: 'Kandy city', latitude: 7.2906, longitude: 80.6337, locationCapturedAt: new Date().toISOString(), locationSharingConsent: true, idempotencyKey: key };
const created = await l('POST', '/help-requests', body);
check('A creates a help request', created.status < 300, String(created.status) + ' ' + created.text.slice(0, 120));
const reqId = created.body?.requestId;
const again = await l('POST', '/help-requests', { ...body, idempotencyKey: uuid() });
check('second active request rejected (duplicate prevention)', again.status === 409, String(again.status));
const replay = await l('POST', '/help-requests', body);
check('same idempotency key is replay-safe', replay.status < 300 && replay.body?.requestId === reqId, String(replay.status));

// ---- discovery: eligible helpers get offers (the system sends offers; helpers accept) ----
let offerN, offerK;
for (let i = 0; i < 25 && !(offerN || offerK); i++) {
  await sleep(1000);
  offerN = ((await n('GET', '/help-offers/mine')).body ?? []).find((o) => o.requestId === reqId);
  offerK = ((await k('GET', '/help-offers/mine')).body ?? []).find((o) => o.requestId === reqId);
}
console.log('offers: Nimali', !!offerN, 'Kasun', !!offerK);
check('at least one eligible helper receives an offer', !!(offerN || offerK));
const [helper, hu, offer] = offerN ? [n, 'Nimali', offerN] : [k, 'Kasun', offerK];
const [other, otherOffer] = offerN ? [k, offerK] : [n, offerN];
check('requester is not offered their own request', !((await l('GET', '/help-offers/mine')).body ?? []).some((o) => o.requestId === reqId));
check('offer shows only an approximate area (no coordinates)', offer.approximateLocationLabel != null && offer.latitude === undefined && offer.longitude === undefined, JSON.stringify(offer).slice(0, 160));
const outsiderOffers = ((await m('GET', '/help-offers/mine')).body ?? []).filter((o) => o.requestId === reqId);
console.log('outsider offers', outsiderOffers.length);

// ---- privacy: the request as seen by others ----
const asOutsider = await m('GET', `/help-requests/${reqId}`);
check('outsider cannot read the request', asOutsider.status === 403 || asOutsider.status === 404, String(asOutsider.status));
const asHelperPre = await helper('GET', `/help-requests/${reqId}`);
console.log('helper pre-accept read', asHelperPre.status);

// ---- accept (concurrent) ----
const accepts = await Promise.all([helper('POST', `/help-offers/${offer.offerId}/accept`, { expectedVersion: offer.version, idempotencyKey: uuid() }),
  otherOffer ? other('POST', `/help-offers/${otherOffer.offerId}/accept`, { expectedVersion: otherOffer.version, idempotencyKey: uuid() }) : Promise.resolve({ status: 0 })]);
console.log('accept statuses', accepts.map((a) => a.status));
const okCount = accepts.filter((a) => a.status < 300).length;
check('exactly one helper wins a concurrent accept', okCount === 1, accepts.map((a) => a.status).join('/'));
const winner = accepts[0].status < 300 ? [helper, hu] : [other, hu === 'Nimali' ? 'Kasun' : 'Nimali'];

// ---- assignment ----
const mine = ((await winner[0]('GET', '/assignments/mine')).body ?? []).find((a) => a.requestId === reqId);
check('winner has an assignment', !!mine);
const reqNow = (await l('GET', `/help-requests/${reqId}`)).body;
check('requester sees the helper as assigned', reqNow.assignment?.helperDisplayName != null && reqNow.status >= 3, `status=${reqNow.status}`);
const reqLoc = JSON.stringify(reqNow.location ?? reqNow);
check('requester response has no helper coordinates', !/"latitude"|"longitude"/i.test(JSON.stringify(reqNow.assignment ?? {})));
const asHelperPost = (await winner[0]('GET', `/help-requests/${reqId}`)).body;
check('assigned helper sees an approximate label only', asHelperPost?.location?.latitude == null && asHelperPost?.location?.longitude == null, JSON.stringify(asHelperPost?.location));

// ---- invalid transitions ----
const arrivedEarly = await winner[0]('PATCH', `/assignments/${mine.assignmentId}/status`, { status: 'ARRIVED', expectedVersion: mine.version, idempotencyKey: uuid() });
check('Arrived before OnTheWay is rejected', arrivedEarly.status >= 400, String(arrivedEarly.status));
const wrongUser = await m('PATCH', `/assignments/${mine.assignmentId}/status`, { status: 'ON_THE_WAY', expectedVersion: mine.version, idempotencyKey: uuid() });
check('non-assigned user cannot update the assignment', wrongUser.status === 403 || wrongUser.status === 404, String(wrongUser.status));
const requesterUpdate = await l('PATCH', `/assignments/${mine.assignmentId}/status`, { status: 'ON_THE_WAY', expectedVersion: mine.version, idempotencyKey: uuid() });
check('requester cannot mark the helper on the way', requesterUpdate.status >= 400, String(requesterUpdate.status));

// ---- lifecycle ----
const otw = await winner[0]('PATCH', `/assignments/${mine.assignmentId}/status`, { status: 'ON_THE_WAY', expectedVersion: mine.version, idempotencyKey: uuid() });
check('helper marks OnTheWay', otw.status === 200, String(otw.status));
const stale = await winner[0]('PATCH', `/assignments/${mine.assignmentId}/status`, { status: 'ON_THE_WAY', expectedVersion: mine.version, idempotencyKey: uuid() });
check('stale version / repeat is rejected safely', stale.status >= 400, String(stale.status));
check('requester sees OnTheWay', (await l('GET', `/help-requests/${reqId}`)).body.status === 4);
const arr = await winner[0]('PATCH', `/assignments/${mine.assignmentId}/status`, { status: 'ARRIVED', expectedVersion: otw.body.version, idempotencyKey: uuid() });
check('helper marks Arrived', arr.status === 200, String(arr.status));
check('requester sees Arrived', (await l('GET', `/help-requests/${reqId}`)).body.status === 5);
const helperComplete = await winner[0]('POST', `/help-requests/${reqId}/complete`, { requestId: reqId, expectedVersion: (await l('GET', `/help-requests/${reqId}`)).body.version, idempotencyKey: uuid() });
check('helper cannot complete the requester request', helperComplete.status >= 400, String(helperComplete.status));
const cur = (await l('GET', `/help-requests/${reqId}`)).body;
const comp = await l('POST', `/help-requests/${reqId}/complete`, { requestId: reqId, expectedVersion: cur.version, idempotencyKey: uuid() });
check('requester completes the request', comp.status < 300, String(comp.status));
const final = (await l('GET', `/help-requests/${reqId}`)).body;
check('request is Completed', final.status === 6, `status=${final.status}`);
const dup = await l('POST', `/help-requests/${reqId}/complete`, { requestId: reqId, expectedVersion: final.version, idempotencyKey: uuid() });
check('duplicate completion rejected', dup.status >= 400, String(dup.status));
check('active queue no longer lists it', !((await l('GET', '/help-requests/mine')).body ?? []).some((r) => r.requestId === reqId && r.status >= 1 && r.status <= 5));
check('history still lists it', ((await l('GET', '/help-requests/mine')).body ?? []).some((r) => r.requestId === reqId && r.status === 6));

// ---- feedback ----
const crossFb = await m('POST', `/help-requests/${reqId}/feedback`, { requestId: reqId, stars: 5, comment: 'x', idempotencyKey: uuid() });
check('cross-account feedback rejected', crossFb.status >= 400, String(crossFb.status));
const fb = await l('POST', `/help-requests/${reqId}/feedback`, { requestId: reqId, stars: 5, comment: 'Very helpful', idempotencyKey: uuid() });
check('requester submits feedback', fb.status < 300, String(fb.status));
const fb2 = await l('POST', `/help-requests/${reqId}/feedback`, { requestId: reqId, stars: 4, comment: 'again', idempotencyKey: uuid() });
check('second feedback rejected', fb2.status >= 400, String(fb2.status));
const events = await l('GET', `/help-requests/${reqId}/events`);
console.log('status history entries', Array.isArray(events.body) ? events.body.length : events.status);

// ---- expired / revoked session ----
const badToken = await fetch(base + '/help-requests/mine', { headers: { authorization: 'Bearer ' + L.accessToken.slice(0, -4) + 'abcd' } });
check('tampered token rejected', badToken.status === 401, String(badToken.status));

console.log(`\n${results.filter((r) => r[1]).length}/${results.length} passed; requestId=${reqId}`);
fs.writeFileSync(process.env.TEMP + '/helpme-last.txt', String(reqId));
