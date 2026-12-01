// review-4 fixes: M1 (hold the "no" dialog until /me answers), L1 (old-issuer
// sessions get "log in again", nothing cleared), L2 (interface doc), L3 (comment).
const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); if (s.split(a).length > 2) throw new Error('twice'); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const A = 'components/sc/tasks/ScAuthTask.brs';
rep(A, `' asks /account/me, the one call that may end a session. A record from the OLD wchupload sign-in (no issuer) keeps the
' old call to wchupload, unchanged on the wire: whether mysda accepts its`, `' asks /account/me, the one call that may end a session.
' A record from the OLD wchupload sign-in (no issuer) keeps the
' old call to wchupload, unchanged on the wire: whether mysda accepts its`);
const X = 'components/sc/tasks/ScAuthTask.xml';
rep(X, `  result: { kind, ok, reason, status, access }`, `  result: { kind, ok, reason, status, access } (+ refused for checkAccess)`);
rep(X, `    access (checkAccess): "yes" | "no" | "unauthorized" | "error"`, `    access (checkAccess): "yes" | "no" | "unauthorized" | "error"
                          ("unauthorized" only when no session is stored; a
                          401/403 is "no" and never clears the session)
    refused (checkAccess): true when the 401/403 message refused the sign-in;
                          the scene then asks "me", the only call that may end
                          a session (owner, 2026-11-27)`);
const S = 'components/sc/ScScene.brs';
rep(S, `sub onMeDone(msg as object)
    res = msg.getRoSGNode().result
    m.meTask = invalid
    if type(res) <> "roAssociativeArray" then return
    if res.ok = true or res.reason = "signedOut" then publishSession()
end sub`, `sub onMeDone(msg as object)
    res = msg.getRoSGNode().result
    m.meTask = invalid
    if type(res) <> "roAssociativeArray" then return
    if res.ok = true or res.reason = "signedOut" then publishSession()
    ' A recording was waiting on a refused catch-up check: now that /me has
    ' answered, say the right thing (review-4 M1).
    waiting = (m.waitMe = true)
    m.waitMe = false
    if not waiting or m.pendingPlay = invalid then return
    if res.reason = "signedOut"
        m.global.openDialog = { id: "needLogin", title: "Please log in again", body: "Your session has ended. Log in to keep watching recordings.", buttons: ["Log in", "Not now"] }
    else if res.ok = true
        m.global.openDialog = { id: "needSub", title: "Catch-up isn't on this account yet", body: ScSubscribeText() + ScQrHint(" Or scan a code on the Account screen."), buttons: ["Account", "Not now"] }
    else
        ' /me could not judge it (a sign-in from the old system, which /me
        ' never checks, or no answer): nothing is cleared; offer a fresh
        ' sign-in (review-4 L1).
        m.global.openDialog = { id: "needLogin", title: "Log in again to watch recordings", body: "mySDAtv didn't accept this sign-in for recordings. Log in again to keep watching.", buttons: ["Log in", "Not now"] }
    end if
end sub`);
rep(S, `    item = m.pendingPlay
    if item = invalid then return
    if access = "yes"
        m.pendingPlay = invalid
        startPlayer(item)`, `    item = m.pendingPlay
    if item = invalid then return
    ' Refused: /me (asked above) decides between "log in again" and "not on
    ' this account"; onMeDone opens the dialog (review-4 M1).
    if res.refused = true and access = "no"
        m.waitMe = true
        return
    end if
    if access = "yes"
        m.pendingPlay = invalid
        startPlayer(item)`);
rep(S, `    if item.scKind = "catchup" and m.global.catchupAccess <> "yes"
        m.pendingPlay = item`, `    if item.scKind = "catchup" and m.global.catchupAccess <> "yes"
        m.pendingPlay = item
        m.waitMe = false`);
const K = 'docs/team/knowledge/mysdatv-api-1-5-contract.md';
rep(K, `  asks \`GET /api/account/me\`, the only call that may end a session (as for \`/play\`).`, `  asks \`GET /api/account/me\`, the only call that may end a session (as for \`/play\`).
  If the viewer had tapped a recording, the answer waits for /me: session ended -> "Please
  log in again"; /me fine -> "Catch-up isn't on this account yet"; /me can't judge it (a
  sign-in from the old wchupload system, which /me never checks, or no answer) -> "Log in
  again to watch recordings", nothing cleared.`);
console.log('ok');
// step 2: m.waitMe = false in ScScene init (read before set would crash).
