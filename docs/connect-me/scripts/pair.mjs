// Connects the livecheck traveler with a demo traveler (request + accept) so a chat exists.
import fs from 'node:fs';
process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0';
const text = fs.readFileSync('C:/Users/RAVI/Desktop/backend solomate/solomate-backend/.env.local-test-accounts', 'utf8').split(String.fromCharCode(13)).join('');
const block = text.split('TRAVELER\n')[1];
const aEmail = /email\s*:\s*(\S+)/.exec(block)[1];
const password = /password\s*:\s*(\S+)/.exec(block)[1];
const base = 'https://localhost:7120/api/v1/connect-me';
const login = async (email) => (await fetch('https://localhost:7120/api/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) })).json();
const A = await login(aEmail);
const M = await login(process.argv[2]);
const call = (u) => async (method, path, body) => { const r = await fetch(base + path, { method, headers: { authorization: `Bearer ${u.accessToken}`, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined }); const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch {} return { status: r.status, body: j }; };
const a = call(A), m = call(M);
const existing = ((await a('GET', '/connections')).body ?? []).find((c) => c.travelerId === M.userId);
if (existing) { console.log('already connected', existing.connectionId); process.exit(0); }
const send = await a('POST', '/requests', { recipientId: M.userId });
console.log('A -> request', send.status);
const pending = ((await m('GET', '/requests')).body ?? []).find((r) => r.status === 'Pending' && r.senderId === A.userId);
const acc = await m('POST', `/requests/${pending.requestId}/accept`, { expectedVersion: pending.version });
console.log('accept', acc.status, acc.body?.connectionId);
