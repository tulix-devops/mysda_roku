// T16 Q6: which page and button on apps.mysdatv.com opens the subscription
// checkout? Read-only GETs of public pages and JS; prints the UI text around
// the checkout call and its callers. Run: node apps-site-subscribe.js
const base = 'https://apps.mysdatv.com';
const get = async (u) => (await fetch(u)).text();
(async () => {
  const pages = ['/', '/login/', '/register/', '/profile/', '/watch/3ABN/', '/watch/'];
  const chunkPages = {};
  for (const p of pages) {
    let h = '';
    try { h = await get(base + p); } catch (e) { continue; }
    for (const m of h.matchAll(/\/_next\/static\/chunks\/[^"']+\.js/g)) (chunkPages[m[0]] = chunkPages[m[0]] || []).push(p);
  }
  for (const [c, ps] of Object.entries(chunkPages)) {
    const js = await get(base + c);
    const at = js.indexOf('/payments/checkout?accessToken=');
    if (at < 0) continue;
    console.log('checkout defined in', c, 'loaded by', ps.join(' '));
    const name = (js.slice(at - 150, at).match(/function (\w+)\(\)\{/) || [])[1];
    console.log('function', name);
    // Call sites: onClick:NAME or NAME() — print the JSX text near each.
    const re = new RegExp('onClick:(?:\\(\\)=>)?' + name + '\\b', 'g');
    for (const m of js.matchAll(re)) {
      const ctx = js.slice(m.index - 400, m.index + 300).replace(/\s+/g, ' ');
      const words = [...ctx.matchAll(/children:"([^"]{2,80})"/g)].map(x => x[1]);
      console.log('call site, nearby text:', words.join(' | '));
    }
    const sub = [...js.matchAll(/children:"([^"]*(?:ubscri|DVR|ecord)[^"]*)"/g)].map(x => x[1]);
    console.log('subscription words in that chunk:', [...new Set(sub)].join(' | '));
  }
})();
