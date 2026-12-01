const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); if (s.split(a).length > 2) throw new Error('twice in ' + f); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const L = 'docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md';
rep(L, `panel hides (and an answer that arrives while the panel is hidden applies at once), so
a viewer with rights always ends on the recordings. The cross-TV statement is the`, `panel hides (and an answer that arrives while the panel is hidden applies at once), so
a viewer with rights ends on the recordings (except while a stream error keeps the panel
up). Back from a recording highlights the one opened from the row, not the last one
watched after Next (the "just watched" wording above is corrected). The cross-TV
statement is the`);
const K = 'docs/team/knowledge/mysdatv-api-1-5-contract.md';
rep(K, `  days of an hourly channel; the Catch-up screen keeps the full range). Switching channel
  from the live row loads the new channel's recordings.`, `  days of an hourly channel; the Catch-up screen keeps the full range). Switching channel
  from the live row (only shown to a rights holder while that channel has no recordings,
  or under the late rule below) loads the new channel's recordings; that OK counts as the
  viewer's hand on the row, so the live row stays until the panel next hides.`);
console.log('ok');
