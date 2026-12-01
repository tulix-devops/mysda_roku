const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); if (s.split(a).length > 2) throw new Error('twice in ' + f + ': ' + a.slice(0, 80)); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const P = 'components/sc/ScPlayer.brs';
rep(P, `    lab(m.top.findNode("tabRec"), m.t.fXB, 20, m.t.cText2)
    lab(m.top.findNode("tabLive"), m.t.fXB, 20, m.t.cText2)
    tb = m.top.findNode("tabBar")
    tb.uri = ScShape("r2")
    tb.blendColor = m.t.cAccent

`, ``);
rep(P, `sub hideChrome()
    if m.errored then return
    ' A paused recording keeps its controls up.
    if m.mode = "catchup" and m.video.state = "paused" then return
    m.chrome.visible = false
end sub`, `sub hideChrome()
    if m.errored then return
    ' A paused recording keeps its controls up.
    if m.mode = "catchup" and m.video.state = "paused" then return
    m.chrome.visible = false
    ' Catch-up (or the channel's recordings) arrived while the viewer was
    ' using the live strip: it was left alone under their hand; now the
    ' panel is down, the next time it shows it is the recordings (owner,
    ' 2026-11-26: no live channels for a viewer with catch-up).
    if m.mode = "live" and m.row = "live" and m.recs.count() > 0
        m.row = "rec"
        m.rowPicked = false
        drawRows()
    end if
end sub`);
rep(P, `' The playing channel's recordings (schedule node scRecent, newest first),
' or none when the viewer has no catch-up. Keeps the highlighted recording
' across a reload; shows the Recordings row unless the viewer has already
' used the strip (it never swaps under a moving hand).`, `' The playing channel's recordings (schedule node scRecent, newest first),
' or none when the viewer has no catch-up. Keeps the highlighted recording
' across a reload. With recordings the panel is the Recordings row ONLY (no
' live channels, no tab line: owner, 2026-11-26); without, the live strip.
' A late answer never swaps the row under a moving hand: hideChrome swaps
' it once the panel is down.`);
rep(P, `sub drawRows()
    hasRecs = (m.recs.count() > 0)
    m.top.findNode("tabs").visible = hasRecs
    m.top.findNode("strip").visible = (m.row = "live")
    m.top.findNode("recRow").visible = (m.row = "rec")
    if hasRecs then drawTabs()
    if m.row = "rec" then drawRecRow() else drawStrip()
end sub

' "RECORDINGS   LIVE CHANNELS": the shown row white over an accent bar.
sub drawTabs()
    a = m.top.findNode("tabRec")
    b = m.top.findNode("tabLive")
    wa = ScTextW(a.text, 20, "xb")
    wb = ScTextW(b.text, 20, "xb")
    a.width = wa + 4
    b.width = wb + 4
    b.translation = [wa + 40, 0]
    bar = m.top.findNode("tabBar")
    if m.row = "rec"
        a.color = m.t.cText
        b.color = m.t.cText2
        bar.translation = [0, 38]
        bar.width = wa
    else
        a.color = m.t.cText2
        b.color = m.t.cText
        bar.translation = [wa + 40, 38]
        bar.width = wb
    end if
end sub
`, `sub drawRows()
    m.top.findNode("strip").visible = (m.row = "live")
    m.top.findNode("recRow").visible = (m.row = "rec")
    if m.row = "rec" then drawRecRow() else drawStrip()
end sub
`);
rep(P, `    if m.recs.count() > 0 then hint = hint + " · Up for recordings"
`, ``);
rep(P, `    m.top.findNode("stripHint").text = "Left / Right to choose · OK to watch this recording · Down for live channels"`, `    m.top.findNode("stripHint").text = "Left / Right to choose · OK to watch this recording"`);
rep(P, `        if m.recs.count() > 0 and (key = "up" or key = "down")
            if key = "down" then m.row = "live" else m.row = "rec"
            drawRows()
            return true
        end if
`, ``);
const X = 'components/sc/ScPlayer.xml';
rep(X, `      <!-- A subscribed viewer's two rows, one on screen at a time: the
           channel's recordings (getdvr.php, newest first) or the other live
           channels. Without catch-up there is no tab line, only the strip. -->
      <Group id="tabs" translation="[96, 646]" visible="false">
        <Label id="tabRec" text="RECORDINGS" height="34" vertAlign="center" />
        <Label id="tabLive" text="LIVE CHANNELS" height="34" vertAlign="center" />
        <Poster id="tabBar" uri="" translation="[0, 38]" width="0" height="4" />
      </Group>
`, `      <!-- One row: a viewer with catch-up sees the playing channel's
           recordings (getdvr.php, newest first) and no live channels (owner,
           2026-11-26); everyone else, or a channel with no recordings yet,
           sees the other live channels. -->
`);
console.log('ok');
