// T83 (2026-12-10): copy of the T26 paid-films fixture plus GET /fx/prices?off=1|0 -
// off=1 drops every price_cents (no price tag anywhere: the buy popup must not
// offer the Movies pass); relaunch the channel so it reads the lists again.
//
// T26 fixture server, API 1.6.0 (paid films; copied from
// ../2026-11-25-mysda-api-1-5/tools and extended): the films, series and
// play endpoints with made-up content, because the real API has 2 films and
// 0 series (2026-11-25) and no account here may be signed in by an agent.
//
// Paid state (no token: the app sends none to a fixture server; this
// server's own state stands in for the viewer):
//   GET /fx/state                     -> { viewer, pass, bought }
//   GET /fx/viewer?is=out|in          signed out (play -> 401) / signed in (403 until paid)
//   GET /fx/pay?item=<film or series slug> | /fx/pay?pass=1   "paid on the phone"
//   GET /fx/reset                     viewer in, nothing bought, no delay, no fault
//   GET /fx/slow?ms=4000              every play answer waits this long (Cancel, double press)
//   GET /fx/fail?code=500             every play answers this (0 = off) (review-1 C3)
//   GET /api/films/{slug}/play?format=json   200 | 401 | 403 | 404 | 503, as the spec
// Films: fixture-film-one / -two FREE; fixture-paid PAID $4.99;
//   fixture-pass-only PAID, no price (pass only); fixture-locked PAID $2.99,
//   play answers 503 VOD_LOCK_OFF; fixture-ten PAID $10.00 (price "$10").
// Series: fixture-chronicles PAID $19.99 - S1 E1 FREE (20 s, then the
//   paid S1 E2 is next), S1 E3 FREE, the rest PAID.
// The Roku reads it when deployed with `tools/deploy.ps1 -Fixtures http://<pc-ip>:8787`.
//
//   node fixture-server.js [port]        (default 8787, listens on all interfaces)
//
// Shapes follow https://mysda.itulix.com/api/public/openapi.json (1.5.0):
//   GET /api/public/films                      { films: [Film], paging }
//   GET /api/public/series                     { series: [Series], paging }
//   GET /api/public/series/{slug}              { series: Series + { seasons: [Season] } } | 404
//   GET /api/public/series/{slug}/episodes     { episodes: [Episode], paging } | 400 | 404
//   GET /fx/poster/<name>.png                  a generated 640x360 poster
//   GET /fx/short.m3u8                         a 20-s VOD playlist (the first two
//        segments of the public Mux test stream), so the end of an episode and
//        the automatic next one can be seen without seeking (review-2 N4)
// Every request is logged, so the device's calls can be read back.
// Series in the fixture, each for one state of the Series page:
//   fixture-chronicles  2 seasons: S1 3 episodes, S2 62 episodes (2 pages, lookahead)
//   fixture-gone        listed, but its page answers 404 ("isn't available")
//   fixture-empty       listed, its page has no seasons ("No episodes yet")
//   fixture-broken      its page answers 500 ("Couldn't reach", Try again)
//   fixture-many        14 seasons of 2 episodes (the season pills scroll; review C1)
'use strict';
const http = require('http');
const zlib = require('zlib');

const port = Number(process.argv[2] || 8787);
const state = { viewer: 'in', pass: false, bought: new Set(), slow: 0, fail: 0, noPrices: false };
const unprice = list => state.noPrices ? list.map(x => ({ ...x, price_cents: null })) : list;
const PASS = { price_cents: 1000, buy_url: 'https://mysda.itulix.com/buy/pass' };
let base = '';   // http://<host>:<port>, from the request's Host header

// Public HLS test streams (the app accepts any https playlist only with
// fixtures on: ScHlsOk).
const HLS_A = 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8';
const HLS_B = 'https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_4x3/bipbop_4x3_variant.m3u8';

function poster(name) { return `${base}/fx/poster/${name}.png`; }

function films() {
  return [
    { slug: 'fixture-film-one', title: 'Fixture Film One', description: 'A test film from the T26 fixture server.', year: '2024', genre: 'Documentary', poster_url: poster('film1'), duration_s: 596.5, access: 'FREE', price_cents: null, hls_url: HLS_A, page_url: 'https://mysda.itulix.com/films/fixture-film-one' },
    { slug: 'fixture-film-two', title: 'Fixture Film Two', description: 'Second test film.', year: '2023', genre: 'Family', poster_url: poster('film2'), duration_s: 1800, access: 'FREE', price_cents: null, hls_url: HLS_B, page_url: 'https://mysda.itulix.com/films/fixture-film-two' },
    paidFilm('fixture-paid', 'Fixture Paid Film', 499, 'film3'),
    paidFilm('fixture-pass-only', 'Fixture Pass Only', null, 'film4'),
    paidFilm('fixture-locked', 'Fixture Locked', 299, 'film5'),
    paidFilm('fixture-ten', 'Fixture Ten Dollars', 1000, 'film6'),
    // Dropped by the app: an hls_url on another host is played only with
    // fixtures on, so this one shows; a bad slug never shows.
    { slug: 'Bad Slug!', title: 'Must not show', access: 'FREE', hls_url: HLS_A },
  ];
}

function paidFilm(slug, title, price, pic) {
  return { slug, title, description: 'A paid test film.', year: '2025', genre: 'Drama', poster_url: poster(pic), duration_s: 5400, access: 'PAID', price_cents: price, hls_url: null, play_url: `https://mysda.itulix.com/api/films/${slug}/play`, buy_url: `https://mysda.itulix.com/buy/films/${slug}`, page_url: `https://mysda.itulix.com/films/${slug}` };
}

const SEASONS = { 1: 3, 2: 62 };

function seriesList() {
  return [
    { slug: 'fixture-chronicles', title: 'Fixture Chronicles', description: 'Two seasons of test episodes: the second has 62, in two pages, to prove the lookahead.', year: '2019–2024', genre: 'Drama', poster_url: poster('series1'), access: 'PAID', price_cents: 1999, buy_url: 'https://mysda.itulix.com/buy/series/fixture-chronicles', season_count: 2, episode_count: 65, page_url: 'https://mysda.itulix.com/series/fixture-chronicles' },
    { slug: 'fixture-gone', title: 'Fixture Gone', description: 'Its page answers 404.', year: '2020', genre: 'Test', poster_url: poster('series2'), access: 'FREE', price_cents: null, season_count: 1, episode_count: 4, page_url: 'https://mysda.itulix.com/series/fixture-gone' },
    { slug: 'fixture-empty', title: 'Fixture Empty', description: 'No seasons with episodes.', year: '2021', genre: 'Test', poster_url: null, access: 'FREE', price_cents: null, season_count: 0, episode_count: 0, page_url: 'https://mysda.itulix.com/series/fixture-empty' },
    { slug: 'fixture-many', title: 'Fixture Many Seasons', description: '14 seasons, to make the season pills scroll.', year: '2010–2024', genre: 'Test', poster_url: poster('series4'), access: 'FREE', price_cents: null, season_count: 14, episode_count: 28, page_url: 'https://mysda.itulix.com/series/fixture-many' },
    { slug: 'fixture-broken', title: 'Fixture Broken', description: 'Its page answers 500.', year: '2022', genre: 'Test', poster_url: poster('series3'), access: 'FREE', price_cents: null, season_count: 1, episode_count: 2, page_url: 'https://mysda.itulix.com/series/fixture-broken' },
  ];
}

function episode(season, n) {
  return {
    slug: `fixture-chronicles-s${season}e${n}`,
    title: n === 1 ? (season === 1 ? 'Pilot' : 'A New Start') : `Chapter ${n}`,
    description: `Season ${season}, episode ${n} of the fixture series.`,
    season, episode: n,
    // Episode 2 of season 1 has its own picture; the rest use the series' (null).
    poster_url: season === 1 && n === 2 ? poster('ep-s1e2') : null,
    duration_s: n % 2 ? 596.5 : 1800,
    // API 1.6.0: S1 E1 and S1 E3 are FREE in the PAID series; the rest PAID.
    access: epFree(season, n) ? 'FREE' : 'PAID',
    // S1 E1 is 20 s long: its end hands over to S1 E2 on its own (review-2 N4),
    // which is PAID: the hand-off goes through the play gate.
    hls_url: !epFree(season, n) ? null : season === 1 && n === 1 ? `${base}/fx/short.m3u8` : (n % 2 ? HLS_A : HLS_B),
    buy_url: epFree(season, n) ? null : 'https://mysda.itulix.com/buy/series/fixture-chronicles',
    ...(season === 1 && n === 1 ? { duration_s: 20 } : {}),
    page_url: `https://mysda.itulix.com/series/fixture-chronicles/fixture-chronicles-s${season}e${n}`,
  };
}

function epFree(season, n) { return season === 1 && (n === 1 || n === 3); }

// The play endpoint's item: a film, or an episode of fixture-chronicles.
function playable(slug) {
  const f = films().find(x => x.slug === slug);
  if (f) return { access: f.access, hls: f.hls_url, key: f.slug, buy: f.buy_url };
  const m = slug.match(/^fixture-chronicles-s(\d+)e(\d+)$/);
  if (m && SEASONS[Number(m[1])] >= Number(m[2])) {
    const e = episode(Number(m[1]), Number(m[2]));
    return { access: e.access, hls: e.hls_url, key: 'fixture-chronicles', buy: 'https://mysda.itulix.com/buy/series/fixture-chronicles' };
  }
  return null;
}

function paged(list, q) {
  let per = Number(q.get('per_page') || 50);
  if (![12, 24, 50, 100].includes(per)) per = 50;
  const total = list.length;
  const pages = Math.max(1, Math.ceil(total / per));
  let page = Math.max(1, Number(q.get('page') || 1));
  if (page > pages) page = pages;   // a page past the end repeats the last (the real API does)
  return { items: list.slice((page - 1) * per, page * per), paging: { page, per_page: per, total, pages } };
}

// ---- a tiny PNG encoder: a 640x360 two-tone poster with a stripe -------------
const crcTable = new Int32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c; });
function crc32(buf) { let c = -1; for (const b of buf) c = crcTable[(c ^ b) & 255] ^ (c >>> 8); return (c ^ -1) >>> 0; }
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
function png(name) {
  const w = 640, h = 360;
  let hash = 0; for (const ch of name) hash = (hash * 31 + ch.charCodeAt(0)) >>> 0;
  const c1 = [40 + hash % 160, 40 + (hash >> 8) % 160, 40 + (hash >> 16) % 160];
  const c2 = c1.map(v => Math.min(255, v + 70));
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 3 + 1)] = 0;
    for (let x = 0; x < w; x++) {
      const band = ((x + y) >> 5) % 2 === 0;
      const c = (y > 140 && y < 220) ? [245, 245, 245] : band ? c1 : c2;
      raw.set(c, y * (w * 3 + 1) + 1 + x * 3);
    }
  }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}

function send(res, code, body, type = 'application/json') {
  const buf = Buffer.isBuffer(body) ? body : Buffer.from(typeof body === 'string' ? body : JSON.stringify(body));
  res.writeHead(code, { 'Content-Type': type, 'Content-Length': buf.length });
  res.end(buf);
}

function handler(req, res) {
  const u = new URL(req.url, 'http://x');
  base = `http://${req.headers.host}`;
  const p = u.pathname;
  let m;
  const t = new Date().toISOString().slice(11, 19);
  const done = (code, body, type) => { console.log(`${t} ${req.method} ${req.url} -> ${code}`); send(res, code, body, type); };
  if (p === '/api/public/films') { const r = paged(unprice(films()), u.searchParams); return done(200, { films: r.items, paging: r.paging, movies_pass: PASS }); }
  if (p === '/api/public/series') { const r = paged(unprice(seriesList()), u.searchParams); return done(200, { series: r.items, paging: r.paging, movies_pass: PASS }); }
  if (p === '/fx/prices') { state.noPrices = u.searchParams.get('off') === '1'; return done(200, { noPrices: state.noPrices }); }
  if (p === '/fx/state') return done(200, { viewer: state.viewer, pass: state.pass, bought: [...state.bought] });
  if (p === '/fx/viewer') { state.viewer = u.searchParams.get('is') === 'out' ? 'out' : 'in'; return done(200, { viewer: state.viewer }); }
  if (p === '/fx/pay') { if (u.searchParams.get('pass')) state.pass = true; const it = u.searchParams.get('item'); if (it) state.bought.add(it); return done(200, { pass: state.pass, bought: [...state.bought] }); }
  if (p === '/fx/reset') { state.viewer = 'in'; state.pass = false; state.bought.clear(); state.slow = 0; state.fail = 0; return done(200, { ok: true }); }
  if (p === '/fx/slow') { state.slow = Math.min(20000, Number(u.searchParams.get('ms')) || 0); return done(200, { slow: state.slow }); }
  if (p === '/fx/fail') { state.fail = Number(u.searchParams.get('code')) || 0; return done(200, { fail: state.fail }); }
  if ((m = p.match(/^\/api\/films\/([a-z0-9-]+)\/play$/)) && state.slow > 0 && !req.slowed) {
    req.slowed = true;
    const ms = state.slow;
    console.log(`   play ${m[1]} held ${ms} ms`);
    return setTimeout(() => handler(req, res), ms);
  }
  if ((m = p.match(/^\/api\/films\/([a-z0-9-]+)\/play$/)) && state.fail) {
    return done(state.fail, { error: { code: 'INTERNAL_ERROR', message: 'fixture fault' } });
  }
  if ((m = p.match(/^\/api\/films\/([a-z0-9-]+)\/play$/))) {
    const auth = req.headers.authorization ? 'with a token' : 'no token';
    console.log(`   play ${m[1]} format=${u.searchParams.get('format')} (${auth}) viewer=${state.viewer} pass=${state.pass} bought=${[...state.bought].join(',')}`);
    const it = playable(m[1]);
    if (!it) return done(404, { error: { code: 'NOT_FOUND', message: 'No such film' } });
    if (it.access === 'FREE') return done(200, { hls_url: it.hls, expires_at: null });
    if (m[1] === 'fixture-locked') return done(503, { error: { code: 'VOD_LOCK_OFF', message: "Paid videos can't be played right now" } });
    const refusal = { buy_url: it.buy, pass_url: PASS.buy_url, pass_price_cents: PASS.price_cents };
    if (state.viewer === 'out') return done(401, { error: { code: 'SIGN_IN_REQUIRED', message: 'Sign in first: this one is paid' }, ...refusal });
    if (state.pass || state.bought.has(it.key)) return done(200, { hls_url: HLS_A, expires_at: new Date(Date.now() + 6 * 3600e3).toISOString() });
    return done(403, { error: { code: 'PURCHASE_REQUIRED', message: 'Buy this movie or get the Movies pass to watch it' }, ...refusal });
  }
  if ((m = p.match(/^\/api\/public\/series\/([a-z0-9-]+)$/))) {
    const s = seriesList().find(x => x.slug === m[1]);
    if (!s || s.slug === 'fixture-gone') return done(404, { error: { code: 'NOT_FOUND', message: 'No such series' } });
    if (s.slug === 'fixture-broken') return done(500, { error: { code: 'INTERNAL', message: 'fixture 500' } });
    let seasons = [];
    if (s.slug === 'fixture-chronicles') seasons = Object.entries(SEASONS).map(([k, v]) => ({ season: Number(k), episode_count: v }));
    if (s.slug === 'fixture-many') seasons = Array.from({ length: 14 }, (_, i) => ({ season: i + 1, episode_count: 2 }));
    return done(200, { series: { ...s, seasons } });
  }
  if ((m = p.match(/^\/api\/public\/series\/([a-z0-9-]+)\/episodes$/))) {
    if (m[1] !== 'fixture-chronicles' && m[1] !== 'fixture-many') return done(404, { error: { code: 'NOT_FOUND', message: 'No such series' } });
    const season = Number(u.searchParams.get('season'));
    const count = m[1] === 'fixture-many' ? (season >= 1 && season <= 14 ? 2 : 0) : SEASONS[season];
    if (!count) return done(400, { error: { code: 'BAD_PARAMETER', message: 'season' } });
    const list = Array.from({ length: count }, (_, i) => episode(season, i + 1));
    const r = paged(list, u.searchParams);
    return done(200, { episodes: r.items, paging: r.paging });
  }
  if ((m = p.match(/^\/fx\/poster\/([a-z0-9-]+)\.png$/))) return done(200, png(m[1]), 'image/png');
  if (p === '/fx/short.m3u8') {
    const seg = 'https://test-streams.mux.dev/x36xhzz/url_6/';
    return done(200, ['#EXTM3U', '#EXT-X-VERSION:3', '#EXT-X-PLAYLIST-TYPE:VOD', '#EXT-X-TARGETDURATION:11',
      '#EXTINF:10.000,', seg + 'url_846/193039199_mp4_h264_aac_hq_7.ts',
      '#EXTINF:10.000,', seg + 'url_847/193039199_mp4_h264_aac_hq_7.ts', '#EXT-X-ENDLIST', ''].join('\n'), 'application/vnd.apple.mpegurl');
  }
  return done(404, 'not found', 'text/plain');
}
http.createServer(handler).listen(port, '0.0.0.0', () => console.log(`fixture server on :${port}`));
