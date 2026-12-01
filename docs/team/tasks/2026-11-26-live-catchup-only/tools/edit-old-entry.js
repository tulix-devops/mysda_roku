const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const L = 'docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md';
rep(L, `## SUPERSEDED 2026-11-25: the "QR cards" section above`, `## SUPERSEDED 2026-11-26: the tab line and Up/Down swap above

Owner, 2026-11-26: a viewer with Catch-up rights sees ONLY the playing channel's
recordings in the live player; the \`RECORDINGS  LIVE CHANNELS\` tab line and the
live-channels row behind Down are removed for them. The cross-TV statement is the
section "Live player: Catch-up rights show that channel's Catch-up" in
[[mysdatv-api-1-5-contract]].

## SUPERSEDED 2026-11-25: the "QR cards" section above`);
console.log('ok');
