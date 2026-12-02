// HelpMe failure and edge scenarios against the real backend.
import fs from 'node:fs';
process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0';
const text = fs.readFileSync('C:/Users/RAVI/Desktop/backend solomate/solomate-backend/.env.local-test-accounts', 'utf8').split(String.fromCharCode(13)).join('');
const password = /password\s*:\s*(\S+)/.exec(text.split('TRAVELER\n')[1])[1];
const base = 'https://localhost:7120/api/v1';
const results = [];
const check = (name, ok, extra = '') => { results.push([name, ok]); console.log(ok ? 'PASS' : 'FAIL', name, extra); };
const uuid = () => crypto.randomUUID();
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const login = async (e) => (await fetch('https://localhost:7120/api/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email: e, password }) })).json();
const who = (u) => async (method, path, body) => { const r = await fetch(base + path, { method, headers: { authorization: 'Bearer ' + u.accessToken, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined }); const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch {} return { status: r.status, body: j }; };

const L = await login('demo.liam@example.test'), N = await login('demo.nimali@example.test'), K = await login('demo.kasun@example.test'), M = await login('demo.maria@example.test');
const l = who(L), n = who(N), k = who(K), m = who(M);
await fetch('https://localhost:7120/api/v1/me/settings/preferences', { method: 'PUT', headers: { authorization: 'Bearer ' + M.accessToken, 'content-type': 'application/json' }, body: JSON.stringify({ preferredLanguageCode: 'en', theme: 'System' }) });

async function setMode(h, enabled) {
  const mode = (await h('GET', '/helpers/helping-mode')).body;
  if (mode.enabled === enabled) return 200;
  return (await h('PUT', '/helpers/helping-mode', { enabled, expectedVersion: mode.version, idempotencyKey: uuid() })).status;
}
async function setAvail(h) {
  const av = (await h('GET', '/helpers/availability')).body;
  return (await h('PUT', '/helpers/availability', { isAvailable: true, latitude: 7.2931, longitude: 80.6395, locationCapturedAt: new Date().toISOString(), locationSharingConsent: true, expectedVersion: av.version, idempotencyKey: uuid() })).status;
}
async function resetRequester() {
  for (const r of ((await l('GET', '/help-requests/mine')).body ?? [])) if (r.status >= 1 && r.status <= 5) await l('POST', `/help-requests/${r.requestId}/cancel`, { requestId: r.requestId, reason: 'reset', expectedVersion: r.version, idempotencyKey: uuid() });
}
const newRequest = async () => (await l('POST', '/help-requests', { categoryCode: 'DIRECTIONS', urgency: 'NORMAL', details: 'Need directions to the Temple of the Tooth please', locationLabel: 'Kandy city', latitude: 7.2906, longitude: 80.6337, locationCapturedAt: new Date().toISOString(), locationSharingConsent: true, idempotencyKey: uuid() }));
const offerFor = async (h, reqId) => ((await h('GET', '/help-offers/mine')).body ?? []).find((o) => o.requestId === reqId);
async function waitOffer(h, reqId, tries = 15) { for (let i = 0; i < tries; i++) { const o = await offerFor(h, reqId); if (o) return o; await sleep(1000); } return null; }

// ---- Withdrawal returns the request to searching and re-offers it ----
await resetRequester();
await setMode(n, true); await setMode(k, true); await setAvail(n); await setAvail(k);
await setMode(m, false); // Maria only becomes available after the request exists
const w = await newRequest();
check('request created', w.status === 201, String(w.status));
const wk = await waitOffer(k, w.body.requestId); const wn = await waitOffer(n, w.body.requestId);
check('both helpers get an offer', !!wk && !!wn);
const accW = await k('POST', `/help-offers/${wk.offerId}/accept`, { expectedVersion: wk.version, idempotencyKey: uuid() });
check('Kasun accepts', accW.status < 300, String(accW.status));
check('Maria enables Helping Mode after the request exists', await setMode(m, true) === 200);
check('Maria sets availability', await setAvail(m) === 200);
await m('PUT', '/helpers/skills', { categoryCodes: ['DIRECTIONS', 'TRANSPORT', 'LANGUAGE'], idempotencyKey: uuid() });
const asgW = ((await k('GET', '/assignments/mine')).body ?? []).find((x) => x.requestId === w.body.requestId);
check('assignment exists', !!asgW);
check('request is Accepted (3)', (await l('GET', `/help-requests/${w.body.requestId}`)).body.status === 3);
const wd = await k('POST', `/assignments/${asgW.assignmentId}/withdraw`, { reason: 'Vehicle problem', expectedVersion: asgW.version, idempotencyKey: uuid() });
check('Kasun withdraws (204)', wd.status === 204 || wd.status === 200, String(wd.status));
const after = (await l('GET', `/help-requests/${w.body.requestId}`)).body;
check('request returns to Searching (1)', after.status === 1, `status=${after.status}`);
check('request no longer shows a helper assignment', !after.assignment || after.assignment.status === 5, JSON.stringify(after.assignment)?.slice(0, 80));
check('requester can still not create a second active request', (await newRequest()).status === 409);
console.log('waiting for the matching worker to re-offer (up to 150 s)...');
let reNimali = null;
for (let i = 0; i < 30 && !reNimali; i++) { await sleep(5000); const o = await offerFor(m, w.body.requestId); if (o && o.status === 1) reNimali = o; const st = (await l('GET', `/help-requests/${w.body.requestId}`)).body.status; if (st > 5) break; }
const reKasun = await offerFor(k, w.body.requestId);
const final = (await l('GET', `/help-requests/${w.body.requestId}`)).body;
console.log('request status now', final.status);
check('a newly available helper (Maria) is offered the resumed request', !!reNimali);
const nimaliAgain = await offerFor(n, w.body.requestId);
console.log('Nimali (offer withdrawn at first accept) offered again?', nimaliAgain ? 'yes status=' + nimaliAgain.status : 'no (approved offer-history policy: no re-offer after withdrawn)');
check('the helper who withdrew (Kasun) is not offered again', !reKasun || reKasun.status !== 1, `status=${reKasun?.status}`);
if (reNimali) {
  const accN = await m('POST', `/help-offers/${reNimali.offerId}/accept`, { expectedVersion: reNimali.version, idempotencyKey: uuid() });
  check('Maria accepts the resumed request', accN.status < 300, String(accN.status));
  check('request is Accepted again', (await l('GET', `/help-requests/${w.body.requestId}`)).body.status === 3);
}
await resetRequester();
console.log(`\n${results.filter((r) => r[1]).length}/${results.length} passed`);
