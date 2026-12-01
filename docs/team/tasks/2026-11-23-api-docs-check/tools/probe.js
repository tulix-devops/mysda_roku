// Read-only probe of the public GET endpoints. No credentials.
const fs = require('fs');
const path = require('path');
const OUT = process.argv[2];
const B = 'https://mysda.itulix.com';
const log = [];
function p(...a) { const s = a.join(' '); console.log(s); log.push(s); }

async function get(url, opts = {}) {
  const t = Date.now();
  const r = await fetch(url, { redirect: 'manual', headers: { 'User-Agent': 'tulix-api-check/1.0' }, ...opts });
  const txt = await r.text();
  let j = null; try { j = JSON.parse(txt); } catch (e) {}
  return { status: r.status, ct: r.headers.get('content-type'), cache: r.headers.get('cache-control'), cors: r.headers.get('access-control-allow-origin'), loc: r.headers.get('location'), len: txt.length, ms: Date.now() - t, j, txt };
}
function keys(o) { return o && typeof o === 'object' ? Object.keys(o).join(',') : String(o); }
function save(name, r) { fs.writeFileSync(path.join(OUT, name), r.txt); }

(async () => {
  // Churches
  let r = await get(B + '/api/public/churches?page=1&per_page=50');
  save('churches-p1.json', r);
  p('churches p1', r.status, r.ct, 'cache=' + r.cache, 'cors=' + r.cors, 'top=' + keys(r.j), 'paging=' + JSON.stringify(r.j.paging), 'states=' + r.j.states.length, 'row keys=' + keys(r.j.churches[0]));
  p('  first row', JSON.stringify(r.j.churches[0]));
  const states = r.j.states;
  const big = states.slice().sort((a, b) => b.churches - a.churches)[0];
  p('  biggest state', JSON.stringify(big), 'state sum', states.reduce((s, x) => s + x.churches, 0));
  const pages = r.j.paging.pages;
  r = await get(B + '/api/public/churches?page=' + (pages + 3) + '&per_page=50');
  p('churches past end page=' + (pages + 3), r.status, 'paging=' + JSON.stringify(r.j.paging), 'rows=' + r.j.churches.length, 'first=' + (r.j.churches[0] || {}).name);
  r = await get(B + '/api/public/churches?per_page=7');
  p('churches per_page=7', r.status, 'paging=' + JSON.stringify(r.j.paging || r.j));
  r = await get(B + '/api/public/churches?per_page=100&state=' + encodeURIComponent(big.state));
  p('churches state=' + big.state, r.status, 'paging=' + JSON.stringify(r.j.paging), 'rows=' + r.j.churches.length, 'states in resp=' + r.j.states.length);
  r = await get(B + '/api/public/churches?state=' + encodeURIComponent(big.state.toLowerCase()));
  p('churches state lower', r.status, 'paging=' + JSON.stringify(r.j.paging));
  r = await get(B + '/api/public/churches?state=Nowhere');
  p('churches state=Nowhere', r.status, 'paging=' + JSON.stringify(r.j.paging), 'rows=' + r.j.churches.length);
  r = await get(B + '/api/public/churches?page=0');
  p('churches page=0', r.status, JSON.stringify(r.j.paging || r.j).slice(0, 200));
  r = await get(B + '/api/public/churches?page=abc');
  p('churches page=abc', r.status, JSON.stringify(r.j.paging || r.j).slice(0, 200));
  // full walk at 100
  const all = [];
  for (let pg = 1; pg <= Math.ceil(237 / 100) + 2; pg++) {
    const x = await get(B + '/api/public/churches?per_page=100&page=' + pg);
    if (x.j.paging.page !== pg) break;
    all.push(...x.j.churches);
  }
  const hosts = {};
  let img = 0, desc = 0, noLink = 0, phone = 0;
  for (const c of all) {
    if (c.image_url) img++; if (c.description) desc++;
    if (!c.youtube_url) noLink++; else { try { const h = new URL(c.youtube_url.trim()).host.replace(/^www\.|^m\./, ''); hosts[h] = (hosts[h] || 0) + 1; } catch (e) { hosts['(bad)'] = (hosts['(bad)'] || 0) + 1; } }
    if (/\(?\d{3}\)?[\s.-]*\d{3}[\s.-]?\d{4}/.test(c.name)) phone++;
  }
  p('churches walk', 'rows=' + all.length, 'image_url set=' + img, 'description set=' + desc, 'no link=' + noLink, 'phone in name=' + phone, 'hosts=' + JSON.stringify(hosts));
  fs.writeFileSync(path.join(OUT, 'churches-all.json'), JSON.stringify(all, null, 1));

  // Content
  r = await get(B + '/api/public/content');
  save('content.json', r);
  p('content', r.status, r.ct, 'cache=' + r.cache, 'len=' + r.len, 'top=' + keys(r.j), 'settings keys=' + keys(r.j && r.j.settings), 'links=' + JSON.stringify(r.j && r.j.settings && r.j.settings.links));
  if (r.j && r.j.channels) p('  content.channels', r.j.channels.length, 'row keys=' + keys(r.j.channels[0]), 'logo=' + r.j.channels[0].logo_url);

  // Films
  r = await get(B + '/api/public/films?per_page=100');
  save('films.json', r);
  p('films', r.status, 'top=' + keys(r.j), 'paging=' + JSON.stringify(r.j && r.j.paging));
  if (r.j && r.j.films && r.j.films.length) {
    p('  film keys=' + keys(r.j.films[0]));
    for (const f of r.j.films) p('  film', JSON.stringify({ slug: f.slug, title: f.title, access: f.access, price_cents: f.price_cents, hls: !!f.hls_url, poster: !!f.poster_url, dur: f.duration_s }));
    const free = r.j.films.find(f => f.access === 'FREE');
    if (free) {
      const pl = await get(B + '/api/films/' + free.slug + '/play');
      p('  play FREE ' + free.slug, pl.status, 'loc=' + pl.loc);
      if (free.hls_url) { const h = await get(free.hls_url); p('  free hls_url', h.status, h.ct, h.txt.slice(0, 40).replace(/\n/g, ' ')); }
    }
    const paid = r.j.films.find(f => f.access === 'PAID');
    if (paid) { const pl = await get(B + '/api/films/' + paid.slug + '/play'); p('  play PAID (signed out) ' + paid.slug, pl.status, pl.txt.slice(0, 80)); }
  }

  // Donate, settings, channels, products, people, faqs
  for (const ep of ['donate', 'settings', 'channels?per_page=100', 'products', 'people', 'faqs', 'channels?category=bogus']) {
    r = await get(B + '/api/public/' + ep);
    save(ep.replace(/[?=&]/g, '_') + '.json', r);
    let extra = '';
    if (r.j && r.j.paging) extra = 'paging=' + JSON.stringify(r.j.paging);
    const arr = r.j && Object.values(r.j).find(Array.isArray);
    if (arr && arr[0]) extra += ' row keys=' + keys(arr[0]);
    p(ep, r.status, 'cache=' + r.cache, 'top=' + keys(r.j), extra);
    if (ep === 'donate') p('  donate', JSON.stringify(r.j));
    if (ep === 'settings') p('  settings.links', JSON.stringify(r.j.settings && r.j.settings.links), 'keys=' + keys(r.j.settings));
    if (ep.startsWith('channels?per')) p('  channels sample', JSON.stringify(r.j.channels[0]), 'n=' + r.j.channels.length);
    if (ep.endsWith('bogus')) p('  ', r.txt.slice(0, 200));
  }

  // Existing backends the apps still use
  for (const cat of [8, 9, 10]) {
    r = await get('https://sda.wchupload.tulix.net/api/content/' + cat + '/list?limit=200');
    const d = r.j && (r.j.data || r.j);
    const items = Array.isArray(d) ? d : (d && (d.items || d.content || d.rows)) || [];
    p('wchupload cat ' + cat, r.status, 'top=' + keys(r.j), 'items=' + (Array.isArray(items) ? items.length : '?'), 'item keys=' + keys(items[0]));
    if (cat === 8) { save('wch-8.json', r); }
  }
  let dvr = null;
  try { const w = JSON.parse(fs.readFileSync(path.join(OUT, 'wch-8.json'), 'utf8')); const s = JSON.stringify(w); const m = s.match(/https?:\/\/livetv\.mysdatv\.com\/api\/getdvr\.php\?id=[^"\\]+/); dvr = m && m[0]; } catch (e) {}
  p('dvr_url found in catalogue:', dvr);
  if (dvr) { r = await get(dvr); save('getdvr.json', r); p('getdvr', r.status, r.ct, 'len=' + r.len, 'top=' + keys(Array.isArray(r.j) ? r.j[0] : r.j)); }
  r = await get('https://livetv.mysdatv.com/api/getfavoritechurch.php');
  p('old getfavoritechurch.php', r.status, 'len=' + r.len);
  r = await get(B + '/api/public/openapi.json');
  p('openapi', r.status, 'version=' + (r.j && r.j.info.version), 'cache=' + r.cache);

  fs.writeFileSync(path.join(OUT, 'probe-log.txt'), log.join('\n') + '\n');
})().catch(e => { console.error('ERR', e); process.exit(1); });
