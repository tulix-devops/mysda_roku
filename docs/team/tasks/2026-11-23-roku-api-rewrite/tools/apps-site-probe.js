// T16 Q6: where does apps.mysdatv.com take a viewer to pay? Read-only GETs of the
// public pages and their JS chunks; no sign-in. Run: node apps-site-probe.js
const base = 'https://apps.mysdatv.com';
const get = async (u) => { const r = await fetch(u, { redirect: 'follow' }); return { status: r.status, url: r.url, text: await r.text() }; };
(async () => {
  const chunks = new Set();
  for (const p of ['/', '/login', '/register', '/profile']) {
    const r = await get(base + p);
    const title = (r.text.match(/<title>([^<]*)<\/title>/) || [])[1];
    console.log(`${p} -> ${r.status} ${r.url} "${title}"`);
    for (const m of r.text.matchAll(/\/_next\/static\/chunks\/[^"']+\.js/g)) chunks.add(m[0]);
  }
  let js = '';
  for (const c of chunks) js += (await get(base + c)).text + '\n';
  console.log('chunks', chunks.size, 'bytes', js.length);
  const seen = new Set();
  for (const m of js.matchAll(/.{0,90}(checkout|subscribe|Subscribe|payment-link|stripe|Stripe|productId|\/payments\/[a-z/-]+).{0,90}/g)) {
    const s = m[0].replace(/\s+/g, ' ');
    const key = m[1] + s.slice(40, 120);
    if (seen.has(key)) continue; seen.add(key);
    console.log('---', s);
    if (seen.size > 30) break;
  }
})();
