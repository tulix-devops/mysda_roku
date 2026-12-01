sub init()
    m.top.functionName = "work"
end sub

sub work()
    kind = m.top.kind
    if kind = "signIn"
        res = signIn()
    else if kind = "checkAccess"
        res = checkAccess()
    else if kind = "me"
        res = refreshMe()
    else if kind = "signOut"
        res = signOut()
    else
        ' An unknown kind does nothing (review C7: it used to log out).
        res = { ok: false, reason: "error", status: 0, access: "" }
    end if
    res.kind = kind
    m.top.password = ""
    m.top.result = res
end sub

' mysda.itulix.com sign-in: {"email","password","return_token":true}.
' Success is 200 {statusCode:200, data:{customer, accessToken}}, the same
' envelope the old wchupload /login gave, so ScWriteAuth stores it as before.
' 401 = wrong email or password, 422 = a field is invalid, 429 = too many tries.
function signIn() as object
    body = FormatJson({ email: m.top.email, password: m.top.password, return_token: true })
    res = ScHttp("POST", ScMysdaBase() + "/account/login", body, [["Content-Type", "application/json"], ["Accept", "application/json"]], 20000)
    out = { ok: false, reason: "error", status: res.code, access: "" }
    if res.code <= 0
        ? "[ScAuthTask] signIn <- "; res.code; " (no answer)"
        out.reason = "network"
        return out
    end if
    json = ParseJson(res.body)
    ' The server's own words, never the email or password: the screen shows
    ' one "don't match" line for every refusal, so this is the only place
    ' a 422 (bad email form) and a 401 (wrong password) can be told apart.
    if type(json) = "roAssociativeArray"
        ? "[ScAuthTask] signIn <- "; res.code; " statusCode="; ScStr(json.statusCode); " message="; Left(ScStr(json.message), 120)
    else
        ? "[ScAuthTask] signIn <- "; res.code; " (not JSON, "; Len(res.body); " bytes)"
    end if
    if res.code = 429
        out.reason = "busy"
        return out
    end if
    if res.code = 405 or json = invalid
        out.reason = "credentials"
        return out
    end if
    code = json.statusCode
    if code = invalid then code = 0
    if code = 200 and json.data <> invalid and json.data.accessToken <> invalid
        ScWriteAuth(json.data)
        out.ok = true
        out.reason = ""
        return out
    end if
    if res.code = 401 or res.code = 403 or res.code = 422 or res.code = 400 or code = 401
        out.reason = "credentials"
    end if
    return out
end function

function bearer(auth as object, withBody as boolean) as object
    h = [["Accept", "application/json"], ["Authorization", "Bearer " + auth.accessToken]]
    if withBody then h.push(["Content-Type", "application/json"])
    return h
end function

' True for the account service's "who are you?" refusals: mysda's own
' {"message":"Sign in first"} and the service's {"message":"Unauthenticated."}
' (both measured 2026-11-23, probe-result.md). Any other 401 message is a
' "no" about the product, and the session stays.
function isAuthRefusal(msg as string) as boolean
    m2 = LCase(msg)
    return Instr(1, m2, "unauthenticated") > 0 or Instr(1, m2, "sign in") > 0
end function

' POST mysda.itulix.com/api/account/check-purchase {productId:15}: the spec
' says "any 2xx means yes" and 401 = "no access, or not signed in (see
' message)". Either way it is only "no catch-up" here: it never clears the
' session (owner, 2026-11-27); a sign-in refusal sets refused so the scene
' asks /account/me, the one call that may end a session.
' A record from the OLD wchupload sign-in (no issuer) keeps the
' old call to wchupload, unchanged on the wire: whether mysda accepts its
' token was never measured, and a wrong guess would sign every existing
' viewer out (review C1). Both answer with the same service's bodies.
function checkAccess() as object
    out = { ok: false, reason: "", status: 0, access: "error", refused: false }
    auth = ScReadAuth()
    if auth = invalid
        out.access = "unauthorized"
        return out
    end if
    body = FormatJson({ productId: 15, collectionId: invalid })
    if ScAuthIsMysda(auth)
        res = ScHttp("POST", ScMysdaBase() + "/account/check-purchase", body, bearer(auth, true), 20000)
    else
        h = bearer(auth, true)
        if ScStr(auth.sessionToken) <> "" then h.push(["X-Session-Token", auth.sessionToken])
        h.push(["X-Session-Token", auth.accessToken])
        res = ScHttp("POST", ScApiBase() + "/payments/customer/check-purchase", body, h, 20000)
    end if
    out.status = res.code
    msg = ""
    json = ParseJson(res.body)
    if type(json) = "roAssociativeArray" then msg = ScStr(json.message)
    ? "[ScAuthTask] checkAccess <- "; res.code; " message="; Left(msg, 120)
    out.access = accessFromAnswer(res.code, res.body, ScAuthIsMysda(auth))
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
' whatever its message, "Unauthenticated." included (owner, 2026-11-27).
function accessFromAnswer(code as integer, body as string, isMysda as boolean) as string
    json = ParseJson(body)
    said = ""
    if type(json) = "roAssociativeArray" then said = LCase(ScStr(json.data))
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
        return "no"
    else if code = 404
        return "no"
    end if
    return "error"
end function

' GET mysda.itulix.com/api/account/me: refreshes the name and email the
' Account screen shows, and finds a session the server has ended. Only for
' a mysda-issued session (review C1); an old one keeps what it stored.
function refreshMe() as object
    out = { ok: false, reason: "", status: 0, access: "" }
    auth = ScReadAuth()
    if auth = invalid
        out.reason = "signedOut"
        return out
    end if
    if not ScAuthIsMysda(auth) then return out
    res = ScHttp("GET", ScMysdaBase() + "/account/me", "", bearer(auth, false), 15000)
    out.status = res.code
    ? "[ScAuthTask] me <- "; res.code
    if res.code = 200
        json = ParseJson(res.body)
        if type(json) = "roAssociativeArray" and type(json.data) = "roAssociativeArray"
            ScUpdateAuthCustomer(json.data, auth.accessToken)
            out.ok = true
        end if
    else if res.code = 401
        json = ParseJson(res.body)
        msg = ""
        if type(json) = "roAssociativeArray" then msg = ScStr(json.message)
        if isAuthRefusal(msg)
            ScClearAuthIfToken(auth.accessToken)
            out.reason = "signedOut"
        end if
    end if
    return out
end function

' POST mysda.itulix.com/api/account/logout ends a mysda session on the
' server too (best effort: the Roku forgets it whatever the answer). An old
' wchupload session is only forgotten, as before.
function signOut() as object
    auth = ScReadAuth()
    code = 0
    if ScAuthIsMysda(auth)
        res = ScHttp("POST", ScMysdaBase() + "/account/logout", "", bearer(auth, true), 8000)
        code = res.code
        ? "[ScAuthTask] logout <- "; code
    end if
    ScClearAuth()
    return { ok: true, reason: "", status: code, access: "" }
end function
