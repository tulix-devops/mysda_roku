' ============================================================================
' ScNet.brs - HTTP and the stored session, for Task threads only.
'
' Endpoints (T16, 2026-11-23: mysda.itulix.com wherever its API has them):
'   catalogue     GET  https://sda.wchupload.tulix.net/api/content/{8,9,10}/list?limit=200
'                      (streams; mysda has none) + GET mysda /api/public/channels
'                      for the operators' order and names (ScFeedTask)
'   schedule      GET  <dvr_url> = https://livetv.mysdatv.com/api/getdvr.php?id=<stream>
'   sign-in       POST https://mysda.itulix.com/api/account/login  (was wchupload /login)
'   catch-up      POST https://mysda.itulix.com/api/account/check-purchase; a session
'                      from the old wchupload sign-in keeps
'                      POST https://sda.wchupload.tulix.net/api/payments/customer/check-purchase
'   account       GET  mysda /api/account/me, POST mysda /api/account/logout
'   films         GET  mysda /api/public/films, GET mysda /api/films/{slug}/play
'   series        GET  mysda /api/public/series, /api/public/series/{slug},
'                      /api/public/series/{slug}/episodes?season=N (T26, spec 1.5.0)
'   settings      GET  mysda /api/public/settings,
'                      /api/public/account-qrs (the Account QR cards, T26;
'                      they replace the /api/public/donate lookup)
'   churches      GET  mysda /api/public/churches (ScChurchTask)
' The session is registry AUTH/authData, the SAME JSON record the old build
' wrote (LoginScreenApi.SaveAuthData), so a viewer already signed in stays
' signed in across the redesign. issuer "mysda" marks a token from the new
' sign-in; a record without it came from wchupload.
' ============================================================================

function ScApiBase() as string
    return "https://sda.wchupload.tulix.net/api"
end function

' mysda.itulix.com, the new public API (spec 1.1.0). Its /account/* calls
' pass through to the same account service as ScApiBase().
function ScMysdaBase() as string
    return "https://mysda.itulix.com/api"
end function

' Where the films and series lists come from: mysda, or on a sideloaded
' dev build with fixtures on, the fixture server (ScFixtureBase, T26).
function ScCatalogBase() as string
    f = ScFixtureBase()
    if f <> "" then return f + "/api"
    return ScMysdaBase()
end function

' One request, waited on with a timeout. Returns { code, body }: code is the
' HTTP status, 0 on a timeout, negative for a libcurl error
' (knowledge/dev-roku/negative-response-code-is-a-libcurl-error-not-http-status).
function ScHttp(method as string, url as string, body as string, headers as object, timeoutMs as integer) as object
    port = CreateObject("roMessagePort")
    req = CreateObject("roUrlTransfer")
    req.SetMessagePort(port)
    req.SetCertificatesFile("common:/certs/ca-bundle.crt")
    req.InitClientCertificates()
    req.RetainBodyOnError(true)
    req.EnableEncodings(true)
    req.SetUrl(url)
    for each h in headers
        req.AddHeader(h[0], h[1])
    end for
    sent = false
    if method = "GET"
        sent = req.AsyncGetToString()
    else
        req.SetRequest(method)
        sent = req.AsyncPostFromString(body)
    end if
    if not sent then return { code: -1, body: "", headers: [] }
    msg = wait(timeoutMs, port)
    if type(msg) = "roUrlEvent"
        return { code: msg.GetResponseCode(), body: msg.GetString(), headers: msg.GetResponseHeadersArray() }
    end if
    req.AsyncCancel()
    return { code: 0, body: "", headers: [] }
end function

' The FIRST Location in a response chain, "" if none. roUrlTransfer follows
' 30x itself and has no switch to stop it; GetResponseHeadersArray holds
' every hop's headers, so the first hop's Location is still readable after
' the follow (knowledge/dev-roku/urltransfer-follows-redirects-and-forwards-
' custom-headers). The key match is exact, so content-location never counts.
function ScFirstLocation(headers as dynamic) as string
    if type(headers) <> "roArray" then return ""
    for each h in headers
        if type(h) = "roAssociativeArray"
            for each k in h
                if LCase(k) = "location" then return ScStr(h[k]).Trim()
            end for
        end if
    end for
    return ""
end function


' ------------------------------------------------------------- session --

function ScReadAuth() as dynamic
    sec = CreateObject("roRegistrySection", "AUTH")
    if not sec.Exists("authData") then return invalid
    raw = sec.Read("authData")
    if raw = invalid or raw = "" then return invalid
    data = ParseJson(raw)
    if data = invalid or data.expiry = invalid then return invalid
    if CreateObject("roDateTime").AsSeconds() > data.expiry then return invalid
    if data.accessToken = invalid or data.accessToken = "" then return invalid
    return data
end function

' The same record LoginScreenApi.SaveAuthData wrote: 10-day expiry,
' subscribed 0 (the build never learned it), isauth 1.
sub ScWriteAuth(d as object)
    customer = d.customer
    email = ""
    name = ""
    lastname = ""
    cid = 0
    if customer <> invalid
        if customer.email <> invalid then email = customer.email
        if customer.name <> invalid then name = customer.name
        if customer.lastname <> invalid then lastname = customer.lastname
        if customer.id <> invalid then cid = customer.id
    end if
    session = ""
    if d.sessionToken <> invalid then session = d.sessionToken
    rec = {
        accessToken: d.accessToken,
        subscribed: 0,
        expiry: CreateObject("roDateTime").AsSeconds() + 10 * 24 * 60 * 60,
        isauth: 1,
        customerEmail: email,
        customerName: name,
        customerLastname: lastname,
        customerId: cid,
        sessionToken: session,
        issuer: "mysda"
    }
    sec = CreateObject("roRegistrySection", "AUTH")
    sec.Write("authData", FormatJson(rec))
    sec.Flush()
end sub

' GET /account/me's Customer {id,name,lastname,email,...} over the stored
' record's copy; the token and expiry stay as they are.
' Only onto the session that asked (token): a newer sign-in is left alone.
sub ScUpdateAuthCustomer(c as object, token as string)
    sec = CreateObject("roRegistrySection", "AUTH")
    if not sec.Exists("authData") then return
    rec = ParseJson(sec.Read("authData"))
    if type(rec) <> "roAssociativeArray" or ScStr(rec.accessToken) <> token then return
    if ScStr(c.email) <> "" then rec.customerEmail = ScStr(c.email)
    rec.customerName = ScStr(c.name)
    rec.customerLastname = ScStr(c.lastname)
    if c.id <> invalid then rec.customerId = c.id
    sec.Write("authData", FormatJson(rec))
    sec.Flush()
end sub

' Ends the stored session only if it is still the one a refused request
' used: a sign-in that landed while the request was out must survive
' (review C5).
sub ScClearAuthIfToken(token as string)
    cur = ScReadAuth()
    if cur <> invalid and cur.accessToken = token then ScClearAuth()
end sub

' True for a record written by the mysda sign-in (T16). A record from the
' old wchupload sign-in has no issuer: whether mysda accepts its token was
' never measured, so it keeps the old wchupload calls (review C1).
function ScAuthIsMysda(auth as dynamic) as boolean
    return auth <> invalid and ScStr(auth.issuer) = "mysda"
end function

sub ScClearAuth()
    sec = CreateObject("roRegistrySection", "AUTH")
    sec.Delete("authData")
    sec.Flush()
end sub
