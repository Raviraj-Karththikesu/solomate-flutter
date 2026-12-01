// Two-user Connect Me journey against the real backend: request, accept, chat over REST,
// real-time SignalR refresh event, history, and unauthorised access checks.
import fs from 'node:fs';
import * as signalR from '@microsoft/signalr';

process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0';
const text = fs.readFileSync('C:/Users/RAVI/Desktop/backend solomate/solomate-backend/.env.local-test-accounts', 'utf8').split(String.fromCharCode(13)).join('');
const block = text.split('TRAVELER\n')[1];
const aEmail = /email\s*:\s*(\S+)/.exec(block)[1];
const password = /password\s*:\s*(\S+)/.exec(block)[1];
const base = 'https://localhost:7120';
const results = [];
const check = (name, ok, extra = '') => { results.push([name, ok]); console.log(ok ? 'PASS' : 'FAIL', name, extra); };

async function login(email) {
  const r = await fetch(`${base}/api/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email, password }) });
  const j = await r.json();
  if (r.status !== 200) throw new Error(`login ${email} ${r.status}`);
  return { token: j.accessToken, userId: j.userId };
}
const api = (u) => async (method, path, body) => {
  const r = await fetch(`${base}/api/v1/connect-me${path}`, { method, headers: { authorization: `Bearer ${u.token}`, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch {}
  return { status: r.status, body: j };
};

const A = await login(aEmail);
const B = await login('demo.aisha@example.test');
const C = await login('demo.kasun@example.test');
const a = api(A), b = api(B), c = api(C);

// Clean state: disconnect any existing A-B connection / cancel pending so the journey starts fresh.
const existing = (await a('GET', '/connections')).body ?? [];
for (const x of existing) if (x.travelerId === B.userId) { const d = await a('POST', `/connections/${x.connectionId}/disconnect`, { expectedVersion: x.version }); console.log('pre-clean disconnect', d.status); }
const reqs0 = (await a('GET', '/requests')).body ?? [];
for (const r of reqs0) if (r.status === 'Pending' && ((r.senderId === A.userId && r.recipientId === B.userId) || (r.senderId === B.userId && r.recipientId === A.userId))) { const d = await a('POST', `/requests/${r.requestId}/cancel`, { expectedVersion: r.version }); console.log('pre-clean cancel', d.status); }

// Self and anonymous checks
check('self request rejected', (await a('POST', '/requests', { recipientId: A.userId })).status >= 400);
const anon = await fetch(`${base}/api/v1/connect-me/connections`);
check('anonymous cannot list connections', anon.status === 401, String(anon.status));

// A -> B request
const send = await a('POST', '/requests', { recipientId: B.userId });
check('A sends request', send.status < 300, String(send.status));
const dup = await a('POST', '/requests', { recipientId: B.userId });
check('duplicate request rejected', dup.status === 409 || dup.status === 400, String(dup.status));

// B sees and C does not
const bReqs = (await b('GET', '/requests')).body ?? [];
const pending = bReqs.find((r) => r.status === 'Pending' && r.senderId === A.userId);
check('B sees pending request from A', !!pending);
const cReqs = (await c('GET', '/requests')).body ?? [];
check('C does not see A-B request', !cReqs.some((r) => r.requestId === pending?.requestId));
const cAccept = await c('POST', `/requests/${pending.requestId}/accept`, { expectedVersion: pending.version });
check('C cannot accept A-B request', cAccept.status >= 400, String(cAccept.status));
const aAccept = await a('POST', `/requests/${pending.requestId}/accept`, { expectedVersion: pending.version });
check('sender cannot accept own request', aAccept.status >= 400, String(aAccept.status));

// B accepts
const acc = await b('POST', `/requests/${pending.requestId}/accept`, { expectedVersion: pending.version });
check('B accepts', acc.status < 300, String(acc.status));
const connectionId = acc.body?.connectionId;
const aConns = (await a('GET', '/connections')).body ?? [];
const bConns = (await b('GET', '/connections')).body ?? [];
check('A sees the connection', aConns.some((x) => x.connectionId === connectionId));
check('B sees the connection', bConns.some((x) => x.connectionId === connectionId));

// SignalR: B connects; unauthorised C cannot join
const hubFor = (u, transport) => new signalR.HubConnectionBuilder()
  .withUrl(`${base}/hubs/chat`, { accessTokenFactory: () => u.token, transport })
  .configureLogging(signalR.LogLevel.None).build();
let transportUsed = 'WebSockets';
let hubB = hubFor(B, signalR.HttpTransportType.WebSockets);
try { await hubB.start(); } catch (e) {
  console.log('WebSockets hub start failed:', String(e.message).slice(0, 120));
  transportUsed = 'LongPolling';
  hubB = hubFor(B, signalR.HttpTransportType.LongPolling);
  await hubB.start();
}
check(`B connects to the hub (${transportUsed})`, hubB.state === 'Connected');
const refresh = [];
hubB.on('ConnectMeRefreshRequired', () => refresh.push(Date.now()));
await hubB.invoke('JoinConversation', connectionId);
check('B joins the conversation', await hubB.invoke('VerifyConversation', connectionId));

const hubC = hubFor(C, signalR.HttpTransportType.LongPolling);
await hubC.start();
let cDenied = false;
try { await hubC.invoke('JoinConversation', connectionId); } catch { cDenied = true; }
check('C cannot join the A-B conversation', cDenied);
check('C is not verified for the conversation', (await hubC.invoke('VerifyConversation', connectionId).catch(() => false)) === false);
await hubC.stop();

// Anonymous hub connection is refused
let anonDenied = false;
try { const h = new signalR.HubConnectionBuilder().withUrl(`${base}/hubs/chat`, { transport: signalR.HttpTransportType.LongPolling }).configureLogging(signalR.LogLevel.None).build(); await h.start(); } catch { anonDenied = true; }
check('anonymous hub connection refused', anonDenied);

// A sends a real message; B must receive the refresh event and then read it from the server
const messageText = `hello from A ${new Date().toISOString().slice(11, 19)}`;
const sent = await a('POST', '/chat/messages', { connectionId, clientMessageId: crypto.randomUUID(), kind: 'Text', text: messageText, attachmentIds: [] });
check('A sends a message', sent.status < 300, String(sent.status));
for (let i = 0; i < 30 && refresh.length === 0; i++) await new Promise((r) => setTimeout(r, 200));
check('B receives the real-time refresh event', refresh.length > 0);
const bMsgs = (await b('GET', `/chat/connections/${connectionId}/messages?Limit=50`)).body?.messages ?? [];
const got = bMsgs.find((m) => m.text === messageText);
check('B reads the message from the server', !!got && got.senderId === A.userId);
check('sender identity comes from the token', got?.senderId === A.userId);
const cMsgs = await c('GET', `/chat/connections/${connectionId}/messages?Limit=50`);
check('C cannot read the conversation', cMsgs.status >= 400, String(cMsgs.status));
const cSend = await c('POST', '/chat/messages', { connectionId, clientMessageId: crypto.randomUUID(), kind: 'Text', text: 'intruder', attachmentIds: [] });
check('C cannot send into the conversation', cSend.status >= 400, String(cSend.status));
// duplicate clientMessageId must not duplicate
const cid = crypto.randomUUID();
const m1 = await a('POST', '/chat/messages', { connectionId, clientMessageId: cid, kind: 'Text', text: 'dedupe check', attachmentIds: [] });
const m2 = await a('POST', '/chat/messages', { connectionId, clientMessageId: cid, kind: 'Text', text: 'dedupe check', attachmentIds: [] });
const after = (await b('GET', `/chat/connections/${connectionId}/messages?Limit=50`)).body?.messages ?? [];
check('same clientMessageId is not duplicated', after.filter((m) => m.text === 'dedupe check').length === 1, `${m1.status}/${m2.status}`);
// ordering
const seqs = after.map((m) => m.sequence);
console.log('sequences', JSON.stringify(seqs)); check('messages are strictly ordered by sequence', seqs.every((v, i) => i === 0 || v > seqs[i - 1]) || seqs.every((v, i) => i === 0 || v < seqs[i - 1]));

// Receipts and inbox unread
const inboxB = (await b('GET', '/chat/inbox?Limit=50&IsArchived=false')).body?.conversations ?? [];
const row = inboxB.find((x) => x.connectionId === connectionId);
check('B inbox shows unread messages', (row?.unreadCount ?? 0) >= 2, `unread=${row?.unreadCount}`);
const top = Math.max(...after.map((m) => m.sequence));
const rd = await b('POST', '/chat/receipts/read', { connectionId, throughSequence: top });
check('B marks read', rd.status < 300, String(rd.status));
const inboxB2 = (await b('GET', '/chat/inbox?Limit=50&IsArchived=false')).body?.conversations ?? [];
check('unread cleared after read', (inboxB2.find((x) => x.connectionId === connectionId)?.unreadCount ?? 1) === 0);

// Reconnect: new hub connection still reads history from SQL
await hubB.stop();
const hubB2 = hubFor(B, signalR.HttpTransportType.LongPolling);
await hubB2.start();
await hubB2.invoke('JoinConversation', connectionId);
const hist = (await b('GET', `/chat/connections/${connectionId}/messages?Limit=50`)).body?.messages ?? [];
check('history survives a hub reconnect', hist.some((m) => m.text === messageText));

// Block protection: B blocks A -> A cannot send
const blk = await b('POST', '/blocks', { travelerId: A.userId });
check('B blocks A', blk.status < 300, String(blk.status));
const blockedSend = await a('POST', '/chat/messages', { connectionId, clientMessageId: crypto.randomUUID(), kind: 'Text', text: 'after block', attachmentIds: [] });
check('blocked user cannot send', blockedSend.status >= 400, String(blockedSend.status));
const stillVerified = await hubB2.invoke('VerifyConversation', connectionId).catch(() => false);
check('blocked conversation is no longer verified on the hub', stillVerified === false);
await b('DELETE', `/blocks/${A.userId}`);
await hubB2.stop();

console.log(`\n${results.filter((r) => r[1]).length}/${results.length} passed`);
fs.writeFileSync(process.env.TEMP + '/e2e-conn.txt', connectionId ?? '');
