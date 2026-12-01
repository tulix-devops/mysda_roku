// Read-only: can /api/public/channels be joined to the wchupload catalogue?
const get = async u => (await fetch(u, { headers: { Accept: 'application/json' } })).json();
(async () => {
  const pub = (await get('https://mysda.itulix.com/api/public/channels?per_page=100')).channels;
  const wch = [];
  for (const id of [8, 9, 10]) {
    const j = await get(`https://sda.wchupload.tulix.net/api/content/${id}/list?limit=200`);
    for (const it of j.data) {
      const dvr = it.dvr_url || '';
      const m = /[?&]id=([^&]+)/.exec(dvr);
      const a = it.attributes && it.attributes[''];
      wch.push({ list: id, title: (it.title || '').trim(), stream: m ? m[1] : (Array.isArray(a) ? a[1] : ''), src: it.sources && it.sources.primary });
    }
  }
  console.log('public', pub.length, 'wchupload', wch.length);
  let byStream = 0, byName = 0, none = [];
  pub.forEach((p, i) => {
    const m = /\/channels\/([^/]+?)-web\.[a-z]+$/i.exec(p.logo_url || '');
    const sid = m ? m[1] : '';
    const s = wch.find(w => w.stream && w.stream === sid);
    const n = wch.find(w => w.title.toLowerCase() === (p.name || '').trim().toLowerCase());
    if (s) byStream++; if (n) byName++;
    if (!s) none.push(`${i} ${p.slug} | ${p.name} | logo-id=${sid} | name-match=${n ? n.stream : '-'}`);
  });
  console.log('join by logo stream id', byStream, '/ by exact name', byName);
  console.log('unmatched by stream id:\n' + none.join('\n'));
  // order comparison: first 10 of each
  console.log('pub order', pub.slice(0, 10).map(p => p.name).join(' ; '));
  console.log('wch order', wch.slice(0, 10).map(p => p.title).join(' ; '));
  const cats = {}; pub.forEach(p => cats[p.category] = (cats[p.category] || 0) + 1); console.log('cats', JSON.stringify(cats));
})();
