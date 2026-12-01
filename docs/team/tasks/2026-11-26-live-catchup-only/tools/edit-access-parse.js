const fs = require('fs');
process.chdir('D:/Roku/mysdatv');
function rep(f, a, b) { let s = fs.readFileSync(f, 'utf8'); const crlf = s.includes('\r\n'); if (crlf) { a = a.replace(/\r?\n/g, '\r\n'); b = b.replace(/\r?\n/g, '\r\n'); } if (!s.includes(a)) throw new Error('missing in ' + f + ': ' + a.slice(0, 80)); if (s.split(a).length > 2) throw new Error('twice'); s = s.replace(a, () => b); fs.writeFileSync(f, s); }
const A = 'components/sc/tasks/ScAuthTask.brs';
rep(A, `    out.status = res.code
    json = ParseJson(res.body)
    msg = ""
    if type(json) = "roAssociativeArray" then msg = ScStr(json.message)
    ? "[ScAuthTask] checkAccess <- "; res.code; " message="; Left(msg, 120)
    ' A 2xx whose data says false is NO catch-up, on either host (owner,
    ' 2026-11-26: "Yes, parse data"). ScStr reads a boolean as "true" /
    ' "false" whichever type ParseJson gave it, and a string the same way.
    said = ""
    if type(json) = "roAssociativeArray" then said = LCase(ScStr(json.data))
    if res.code >= 200 and res.code < 300 and not ScAuthIsMysda(auth)
        ' The old wchupload call: yes for data:true, or statusCode 200 unless
        ' data says false (it used to say yes on statusCode 200 alone).
        if type(json) <> "roAssociativeArray"
            out.access = "error"
        else if said = "false"
            out.access = "no"
        else if said = "true" or ScStr(json.statusCode) = "200"
            out.access = "yes"
        else
            out.access = "no"
        end if
    else if res.code >= 200 and res.code < 300
        ' The spec: any 2xx means yes - unless data says false.
        out.access = "yes"
        if said = "false" then out.access = "no"
    else if res.code = 401 or res.code = 403
        if isAuthRefusal(msg)
            out.access = "unauthorized"
            ScClearAuthIfToken(auth.accessToken)
        else
            out.access = "no"
        end if
    else if res.code = 404
        out.access = "no"
    end if
    out.ok = (out.access = "yes" or out.access = "no")
    return out`, `    out.status = res.code
    msg = ""
    json = ParseJson(res.body)
    if type(json) = "roAssociativeArray" then msg = ScStr(json.message)
    ? "[ScAuthTask] checkAccess <- "; res.code; " message="; Left(msg, 120)
    out.access = accessFromAnswer(res.code, res.body, ScAuthIsMysda(auth))
    if out.access = "unauthorized" then ScClearAuthIfToken(auth.accessToken)
    out.ok = (out.access = "yes" or out.access = "no")
    return out
end function

' The check-purchase answer as "yes" / "no" / "unauthorized" / "error", with
' no side effects. A 2xx whose data says false is NO catch-up, on either
' host (owner, 2026-11-26: "Yes, parse data"). ScStr reads a boolean as
' "true" / "false" whichever type ParseJson gave it, and a string the same.
function accessFromAnswer(code as integer, body as string, isMysda as boolean) as string
    json = ParseJson(body)
    msg = ""
    said = ""
    if type(json) = "roAssociativeArray"
        msg = ScStr(json.message)
        said = LCase(ScStr(json.data))
    end if
    if code >= 200 and code < 300 and not isMysda
        ' The old wchupload call: yes for data:true, or statusCode 200 unless
        ' data says false (it used to say yes on statusCode 200 alone).
        if type(json) <> "roAssociativeArray" then return "error"
        if said = "false" then return "no"
        if said = "true" or ScStr(json.statusCode) = "200" then return "yes"
        return "no"
    else if code >= 200 and code < 300
        ' The spec: any 2xx means yes - unless data says false.
        if said = "false" then return "no"
        return "yes"
    else if code = 401 or code = 403
        if isAuthRefusal(msg) then return "unauthorized"
        return "no"
    else if code = 404
        return "no"
    end if
    return "error"`);
console.log('ok');
