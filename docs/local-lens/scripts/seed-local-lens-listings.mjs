// Local demo data for Local Lens: creates provider listings through the real provider API, then marks
// them Published directly in the LOCAL database. Publishing is not possible through the app yet
// (listing review submission is policy-gated), so the status flip is a documented local-only shortcut.
// Needs: local backend, provider.local@example.test (see solomate-backend/.env.local-test-accounts),
// the six categories from solomate-angular/docs/portals/scripts/seed-local-lens-categories.mjs, and
// that provider's profile set to Approved in the local DB.
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0';
const t = fs.readFileSync('C:/Users/RAVI/Desktop/backend solomate/solomate-backend/.env.local-test-accounts', 'utf8').split('\r').join('');
const password = /password\s*:\s*(\S+)/.exec(t.split('ADMIN (')[1])[1];
const base = 'https://localhost:7120';
const P = await (await fetch(base + '/api/auth/login', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email: 'provider.local@example.test', password }) })).json();
const call = (m, p, b) => fetch(base + p, { method: m, headers: { authorization: 'Bearer ' + P.accessToken, 'content-type': 'application/json' }, body: b && JSON.stringify(b) }).then(async (r) => ({ s: r.status, j: await r.json().catch(() => null) }));
const cats = (await call('GET', '/api/v1/service-categories')).j.data;
const bySlug = Object.fromEntries(cats.map((c) => [c.slug, c.categoryId]));
const existing = (await call('GET', '/api/v1/provider/listings?page=1&pageSize=50')).j;
const have = new Set((existing?.data?.items ?? existing?.items ?? []).map((l) => l.title));
const wanted = [
  ['food', 'Food experience', 'Kandy street food evening walk', 'Taste kottu, hoppers and short eats with a local host.', 'Kandy city', 3500, 5000],
  ['local-guide', 'Local guide', 'Sigiriya village guided walk', 'A half-day walk through village paths with a local guide.', 'Sigiriya', 4000, 6000],
  ['new-places', 'Hidden spot', 'Ella sunrise viewpoint trail', 'A quiet trail to a viewpoint most visitors miss.', 'Ella', 1500, 2500],
  ['festivals-events', 'Festival', 'Kandy Esala Perahera viewing spot', 'Reserved viewing area and a guide to the procession.', 'Kandy city', 8000, 15000],
  ['culture-heritage', 'Workshop', 'Traditional pottery workshop', 'Hands-on clay workshop with a family of potters.', 'Galle', 3000, 4500],
  ['adventure-outdoors', 'Outdoor activity', 'Knuckles range day hike', 'Guided day hike with lunch included.', 'Matale', 6000, 9000],
];
for (const [slug, type, title, description, loc, min, max] of wanted) {
  if (have.has(title)) continue;
  const r = await call('POST', '/api/v1/provider/listings', { categoryId: bySlug[slug], listingType: type, title, description, locationLabel: loc, priceMin: min, priceMax: max, currencyCode: 'LKR' });
  console.log('create', title, r.s);
}
const sql = "SET NOCOUNT ON; UPDATE l SET l.Status='Published' FROM ProviderListings l JOIN ProviderProfiles p ON p.ProviderId=l.ProviderId WHERE p.BusinessName='Ceylon Kitchen Trails' AND p.Status='Approved' AND l.Status='Draft'; SELECT COUNT(*) AS published FROM ProviderListings WHERE Status='Published'";
console.log(execFileSync('sqlcmd', ['-I', '-S', '(localdb)\\MSSQLLocalDB', '-E', '-d', 'SoloMate_LiveCheck_Core_20261129', '-W', '-Q', sql]).toString().trim());
