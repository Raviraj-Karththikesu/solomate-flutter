// Sends a real message as demo.kasun to the livecheck traveler, to watch it arrive live in the app.
import fs from 'node:fs';
process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0';
const text = fs.readFileSync('C:/Users/RAVI/Desktop/backend solomate/solomate-backend/.env.local-test-accounts', 'utf8').split(String.fromCharCode(13)).join('');
const block = text.split('TRAVELER\n')[1];
const aEmail = /email\s*:\s*(\S+)/.exec(block)[1];
const password = /password\s*:\s*(\S+)/.exec(block)[1];
const base = 'https://localhost:7120/api';
const login = async (email) => { const j = await (await fetch(`${base}/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) })).json(); return j; };
const A = await login(aEmail);
const K = await login(process.argv[2] ?? 'demo.kasun@example.test');
const h = { authorization: `Bearer ${K.accessToken}`, 'content-type': 'application/json' };
const conns = await (await fetch(`${base}/v1/connect-me/connections`, { headers: h })).json();
const conn = conns.find((c) => c.travelerId === A.userId);
if (!conn) { console.log('no connection with A; connections:', conns.length); process.exit(1); }
const text2 = process.argv[3] ?? `live push ${new Date().toISOString().slice(11, 19)}`;
const r = await fetch(`${base}/v1/connect-me/chat/messages`, { method: 'POST', headers: h, body: JSON.stringify({ connectionId: conn.connectionId, clientMessageId: crypto.randomUUID(), kind: 'Text', text: text2, attachmentIds: [] }) });
console.log('sent', r.status, JSON.stringify(text2), new Date().toISOString().slice(11, 23));
