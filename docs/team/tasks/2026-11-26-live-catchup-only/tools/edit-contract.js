const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const K = 'docs/team/knowledge/mysdatv-api-1-5-contract.md';
rep(K, `Catchup not another LiveChannels when Landscape on TV version". Roku has done this since
2026-11-19 (commit 2405142; captures in \`2026-11-19-live-dvr-login-qr/screenshots/\`:
06 recordings row, 08 tab swap, 10 playing, 11 back to live, 18 back highlights the one
watched, 20 strip for a viewer without rights). The row code is unchanged since then.`, `Catchup not another LiveChannels when Landscape on TV version", and on the reachable
live-channels row Roku kept behind Down: "Remove it" (2026-11-26). Built on Roku
2026-11-19 (captures in \`2026-11-19-live-dvr-login-qr/screenshots/\`: 10 playing, 11 back
to live, 18 back highlights the one watched); the live-channels row and tab line were
removed for viewers with rights on 2026-11-26 (captures in
\`2026-11-26-live-catchup-only/screenshots/\`).`);
rep(K, `- **With rights** (and that channel has recordings): the panel at the bottom opens on
  **RECORDINGS** (that channel's), not on the other live channels. A tab line
  \`RECORDINGS   LIVE CHANNELS\` sits above it; Up/Down swap the two rows, one row on screen
  at a time, so the other channels stay one press away but are never what opens.
  OK on a recording plays it in the catch-up player (seek, pause, Next = the next newer
  recording). Back, or the end of the last recording, returns to THAT channel live with
  the recording just watched highlighted; a second Back leaves the player.
- **Without rights**, or the channel has no recordings yet: today's live channels row,
  no tab line, no dialog.
- **A late answer:** a "yes" that arrives after the viewer pressed any key does not swap
  the row under their hand; the tabs appear and the row stays where they are.`, `- **With rights** (and that channel has recordings): the panel at the bottom is that
  channel's **recordings ONLY**. No live-channels row, no tab line, nothing on Up/Down;
  to watch another channel the viewer goes Back to the app and picks it there.
  OK on a recording plays it in the catch-up player (seek, pause, Next = the next newer
  recording). Back, or the end of the last recording, returns to THAT channel live with
  the recording just watched highlighted; a second Back leaves the player.
- **Without rights**, or the channel has no recordings yet: today's live channels row,
  no dialog.
- **A late answer:** rights or the channel's recordings arriving after the viewer pressed
  any key do not swap the row under their hand (they keep the live row they are using);
  the swap to recordings happens when the panel next hides, so the next time it shows it
  is the recordings.`);
rep(K, `- **Layout on Roku** (1920x1080; positions in px, every number from \`ScPlayer.brs\` /
  \`ScPlayer.xml\`): tab line at x 96, y 646 (ExtraBold 20, 40 px between the two; the
  shown tab white with a 4 px accent bar under it at +38, the other in secondary ink);
  hint line at y 700 (Bold 22, secondary): "Left / Right to choose · OK to watch this
  recording · Down for live channels" on the recordings row, and "... · Up for recordings"
  added to the live row's hint. Cards`, `- **Layout on Roku** (1920x1080; positions in px, every number from \`ScPlayer.brs\` /
  \`ScPlayer.xml\`): hint line at x 96, y 700 (Bold 22, secondary): "Left / Right to
  choose · OK to watch this recording" on the recordings row (the live row keeps "Left /
  Right to switch · OK for the channel page"). Cards`);
rep(K, `- Not verified with a real subscribed account on Roku: the 2026-11-19 captures used a
  debug override of the access answer.`, `- Not verified with a real subscribed account on Roku: the 2026-11-19 and 2026-11-26
  captures used a debug override of the access answer.`);
console.log('ok');
