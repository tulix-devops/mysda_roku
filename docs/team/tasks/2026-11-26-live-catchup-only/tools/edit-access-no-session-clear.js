const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); if (s.split(a).length > 2) throw new Error('twice'); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const A = 'components/sc/tasks/ScAuthTask.brs';
rep(A, `    out.access = accessFromAnswer(res.code, res.body, ScAuthIsMysda(auth))
    if out.access = "unauthorized" then ScClearAuthIfToken(auth.accessToken)
    out.ok = (out.access = "yes" or out.access = "no")
    return out
end function

' The check-purchase answer as "yes" / "no" / "unauthorized" / "error", with
' no side effects. A 2xx whose data says false is NO catch-up, on either
' host (owner, 2026-11-26: "Yes, parse data"). ScStr reads a boolean as
' "true" / "false" whichever type ParseJson gave it, and a string the same.`, `    out.access = accessFromAnswer(res.code, res.body, ScAuthIsMysda(auth))
    ' A refusal here never ends the session: only /account/me may (owner,
    ' 2026-11-27: "Only /account/me"). The scene asks /me when it sees this.
    out.refused = ((res.code = 401 or res.code = 403) and isAuthRefusal(msg))
    out.ok = (out.access = "yes" or out.access = "no")
    return out
end function

' The check-purchase answer as "yes" / "no" / "error", with no side effects.
' A 2xx whose data says false is NO catch-up, on either host (owner,
' 2026-11-26: "Yes, parse data"); ScStr reads a boolean as "true" / "false"
' whichever type ParseJson gave it, and a string the same. A 401/403 is "no"
' whatever its message, "Unauthenticated." included (owner, 2026-11-27).`);
rep(A, `    else if code = 401 or code = 403
        if isAuthRefusal(msg) then return "unauthorized"
        return "no"`, `    else if code = 401 or code = 403
        return "no"`);
// msg is no longer used inside accessFromAnswer
rep(A, `    json = ParseJson(body)
    msg = ""
    said = ""
    if type(json) = "roAssociativeArray"
        msg = ScStr(json.message)
        said = LCase(ScStr(json.data))
    end if`, `    json = ParseJson(body)
    said = ""
    if type(json) = "roAssociativeArray" then said = LCase(ScStr(json.data))`);
rep(A, `' POST mysda.itulix.com/api/account/check-purchase {productId:15}: the spec
' says "any 2xx means yes" and 401 = "no access, or not signed in (see
' message)".`, `' POST mysda.itulix.com/api/account/check-purchase {productId:15}: the spec
' says "any 2xx means yes" and 401 = "no access, or not signed in (see
' message)". Either way it is only "no catch-up" here: it never clears the
' session (owner, 2026-11-27); a sign-in refusal sets refused so the scene
' asks /account/me, the one call that may end a session.`);
const S = 'components/sc/ScScene.brs';
rep(S, `    access = res.access
    ? "[ScScene] catch-up access: "; access; " ("; res.status; ")"`, `    access = res.access
    ? "[ScScene] catch-up access: "; access; " ("; res.status; ")"
    ' check-purchase refused the sign-in: it means no catch-up, nothing more;
    ' /account/me decides whether the session has ended (owner, 2026-11-27).
    if res.refused = true then startMe()`);
console.log('ok');
// step 2 (applied separately): checkAccess's out starts with refused: false, so
// onAccessDone's `res.refused = true` never compares a missing key (crash).
