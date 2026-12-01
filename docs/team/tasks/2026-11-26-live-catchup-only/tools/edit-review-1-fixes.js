const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); if (s.split(a).length > 2) throw new Error('twice in ' + f); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const P = 'components/sc/ScPlayer.brs';
// M1: the "viewer is using it" flag ends when the panel hides.
rep(P, `    m.chrome.visible = false
    ' Catch-up (or the channel's recordings) arrived while the viewer was
    ' using the live strip: it was left alone under their hand; now the
    ' panel is down, the next time it shows it is the recordings (owner,
    ' 2026-11-26: no live channels for a viewer with catch-up).
    if m.mode = "live" and m.row = "live" and m.recs.count() > 0
        m.row = "rec"
        m.rowPicked = false
        drawRows()
    end if
end sub`, `    m.chrome.visible = false
    if m.mode <> "live" then return
    ' The panel is down: nobody is using the row now, so a later answer may
    ' set it again (review-1 M1: a yes that arrives while the panel is
    ' hidden must not be held back).
    m.rowPicked = false
    ' Catch-up (or the channel's recordings) arrived while the viewer was
    ' using the live strip: it was left alone under their hand; now the
    ' panel is down, the next time it shows it is the recordings (owner,
    ' 2026-11-26: no live channels for a viewer with catch-up).
    if m.row = "live" and m.recs.count() > 0
        m.row = "rec"
        drawRows()
    end if
end sub`);
// L1
rep('components/sc/ScPlayer.xml', `             A viewer whose account has catch-up (check-purchase "yes") sees
             this channel's recordings there instead; Down / Up swap between
             "Recordings" and "Live channels". OK on a recording plays it,
             and Back from it comes back to this live channel.`, `             A viewer whose account has catch-up (check-purchase "yes") sees
             ONLY this channel's recordings there instead (no live channels,
             no tab line: owner, 2026-11-26). OK on a recording plays it,
             and Back from it comes back to this live channel.`);
// L2
const L = 'docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md';
rep(L, `live-channels row behind Down are removed for them. The cross-TV statement is the`, `live-channels row behind Down are removed for them. The late-answer rule changed too:
a late "yes" is still never applied under a moving hand, but it IS applied once the
panel hides (and an answer that arrives while the panel is hidden applies at once), so
a viewer with rights always ends on the recordings. The cross-TV statement is the`);
// L3, L4
const K = 'docs/team/knowledge/mysdatv-api-1-5-contract.md';
rep(K, `  recording). Back, or the end of the last recording, returns to THAT channel live with
  the recording just watched highlighted; a second Back leaves the player.`, `  recording). Back, or the end of the last recording, returns to THAT channel live with
  the recording opened from the row highlighted (after Next, Roku still highlights the
  first one opened, not the last watched); a second Back leaves the player.`);
rep(K, `- **A late answer:** rights or the channel's recordings arriving after the viewer pressed
  any key do not swap the row under their hand (they keep the live row they are using);
  the swap to recordings happens when the panel next hides, so the next time it shows it
  is the recordings.`, `- **The panel** (the title, clock, hint and row over the video) hides 5 s after the last
  key and never while an error shows; the first key on a hidden panel only brings it back.
- **A late answer:** rights or the channel's recordings arriving while the panel is up
  and the viewer has pressed a key do not swap the row under their hand (they keep the
  live row they are using); the swap to recordings happens when the panel next hides, so
  the next time it shows it is the recordings. An answer that arrives while the panel is
  hidden applies at once (nobody is using the row then).`);
console.log('ok');
