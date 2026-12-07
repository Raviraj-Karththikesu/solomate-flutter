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

const L = await login('demo.liam@example.test'), N = await login('demo.nimali@example.test'), K = await login('demo.kasun@example.test');
const l = who(L), n = who(N), k = who(K);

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
const cancelReq = async (reqId) => { const r = (await l('GET', `/help-requests/${reqId}`)).body; return l('POST', `/help-requests/${reqId}/cancel`, { requestId: reqId, reason: 'test', expectedVersion: r.version, idempotencyKey: uuid() }); };

await resetRequester();
await setMode(n, true); await setMode(k, true); await setAvail(n); await setAvail(k);

// ---- A: no helper available (Helping Mode OFF for both) ----
check('Nimali turns Helping Mode OFF', await setMode(n, false) === 200);
check('Kasun turns Helping Mode OFF', await setMode(k, false) === 200);
const a = await newRequest();
check('request is accepted even with no helper', a.status === 201, String(a.status));
await sleep(5000);
check('no offers go to helpers with Helping Mode OFF', !(await offerFor(n, a.body.requestId)) && !(await offerFor(k, a.body.requestId)));
const aNow = (await l('GET', `/help-requests/${a.body.requestId}`)).body;
check('request stays in the searching states (not falsely matched)', aNow.status === 1 || aNow.status === 2, `status=${aNow.status}`);
const aCancel = await cancelReq(a.body.requestId);
check('requester cancels the searching request', aCancel.status < 300, String(aCancel.status));
check('request shows Cancelled', (await l('GET', `/help-requests/${a.body.requestId}`)).body.status === 7);
check('cancelling twice is rejected', (await cancelReq(a.body.requestId)).status >= 400);

// ---- B: decline ----
await setMode(n, true); await setMode(k, true); await setAvail(n); await setAvail(k);
const b = await newRequest();
const bn = await waitOffer(n, b.body.requestId), bk = await waitOffer(k, b.body.requestId);
check('both eligible helpers get offers', !!bn && !!bk);
const dec = await n('POST', `/help-offers/${bn.offerId}/decline`, { expectedVersion: bn.version, idempotencyKey: uuid() });
check('helper declines an offer', dec.status < 300, String(dec.status));
const declinedListed = await offerFor(n, b.body.requestId);
check('a declined offer is no longer actionable in the helper list', !declinedListed || declinedListed.status !== 1, `listed=${!!declinedListed}`);
const accAfterDecline = await n('POST', `/help-offers/${bn.offerId}/accept`, { expectedVersion: bn.version, idempotencyKey: uuid() });
check('a declined offer cannot then be accepted', accAfterDecline.status >= 400, String(accAfterDecline.status));
check('the other helper still holds a pending offer', (await offerFor(k, b.body.requestId))?.status === 1);

// ---- C: accept, then Helping Mode OFF with an active assignment ----
const accK = await k('POST', `/help-offers/${bk.offerId}/accept`, { expectedVersion: (await offerFor(k, b.body.requestId)).version, idempotencyKey: uuid() });
check('Kasun accepts the remaining offer', accK.status < 300, String(accK.status));
const off = await setMode(k, false);
console.log('Kasun Helping Mode OFF with an active assignment ->', off);
const asg = ((await k('GET', '/assignments/mine')).body ?? []).find((x) => x.requestId === b.body.requestId);
check('active assignment is preserved when Helping Mode goes OFF', !!asg && asg.status >= 1 && asg.status <= 3, `status=${asg?.status}`);
const otw = await k('PATCH', `/assignments/${asg.assignmentId}/status`, { status: 'ON_THE_WAY', expectedVersion: asg.version, idempotencyKey: uuid() });
check('the assigned helper can still progress after turning Helping Mode OFF', otw.status === 200, String(otw.status));
const withdrawn = await k('POST', `/assignments/${asg.assignmentId}/withdraw`, { reason: 'test', expectedVersion: otw.body.version, idempotencyKey: uuid() });
check('helper withdraws from the assignment', withdrawn.status < 300, String(withdrawn.status));
const afterW = (await l('GET', `/help-requests/${b.body.requestId}`)).body;
console.log('request after withdraw: status', afterW.status);
check('requester request is not left matched to a withdrawn helper', afterW.status === 1 || afterW.status === 2 || afterW.status === 8 || afterW.status === 9, `status=${afterW.status}`);
if (afterW.status >= 1 && afterW.status <= 5) await cancelReq(b.body.requestId);

// ---- D: request cancelled while a helper holds a pending offer ----
await setMode(k, true); await setAvail(k);
const d = await newRequest();
const dn = await waitOffer(n, d.body.requestId);
check('offer exists before the requester cancels', !!dn);
await cancelReq(d.body.requestId);
const dAfter = await offerFor(n, d.body.requestId);
check('a pending offer is no longer actionable after the request is cancelled', !dAfter || dAfter.status !== 1, `status=${dAfter?.status}`);
const lateAccept = await n('POST', `/help-offers/${dn.offerId}/accept`, { expectedVersion: dAfter?.version ?? dn.version, idempotencyKey: uuid() });
check('accepting an offer for a cancelled request is rejected', lateAccept.status >= 400, String(lateAccept.status));

await resetRequester();
console.log(`\n${results.filter((r) => r[1]).length}/${results.length} passed`);
