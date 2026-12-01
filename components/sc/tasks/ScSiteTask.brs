sub init()
    m.top.functionName = "work"
end sub

' GET mysda.itulix.com/api/public/settings: flat dotted keys
' ({"phone": ..., "links.donate": ...}), operator-edited. Only what the app
' shows is kept, each value checked (untrusted data).
sub work()
    out = {}
    res = ScHttp("GET", ScMysdaBase() + "/public/settings", "", [["Accept", "application/json"]], 15000)
    if res.code = 200
        json = ParseJson(res.body)
        if type(json) = "roAssociativeArray"
            s = json
            if type(json.settings) = "roAssociativeArray" then s = json.settings
            for each k in ["phone", "phoneUS"]
                v = ScStr(s.Lookup(k)).Trim()
                if phoneOk(v) then out[k] = v
            end for
            e = ScStr(s.Lookup("email")).Trim()
            if emailOk(e) then out.email = e
            p = ScStr(s.Lookup("movies.pass_price")).Trim()
            if priceOk(p) then out.passPrice = p
            ' The web app where a viewer subscribes (owner, Q6: send viewers
            ' to apps.mysdatv.com). Shown as text, so only a plain https
            ' address on a mySDAtv host is kept.
            ' Whole-URL pattern, not a host cut (review N4: a cut at / ? #
            ' let "https://evil.example\.mysdatv.com" through).
            a = ScStr(s.Lookup("links.app")).Trim()
            if Len(a) <= 80 and ScUrlOk(a, "^https://([a-z0-9-]+[.])*mysdatv[.]com(/[A-Za-z0-9._/-]*)?$") then out.appUrl = a
        end if
    end if
    ? "[ScSiteTask] settings <- "; res.code; " kept "; out.count(); " values"
    ' Published now, so a slow QR call never holds back Help (review-4 note).
    m.top.result = out
    ' The Account QR cards (T26, owner 2026-11-25). They replace the two
    ' hard-coded codes and the /public/donate lookup that fed the give code.
    m.top.qrs = accountQrs()
end sub

' GET /api/public/account-qrs: { account_qrs: [{ label, title, description,
' link, qr_png_url, ... }] } in the operators' order. The TV shows each as a
' card with the server's PNG (Roku draws no SVG); `link` is never fetched.
' Untrusted data: the picture only from mysda's own account-qrs path, the
' words trimmed, flattened to one line and cut; a card with no title or no
' picture is left out; three at most (the row's width).
function accountQrs() as object
    items = []
    res = ScHttp("GET", ScMysdaBase() + "/public/account-qrs", "", [["Accept", "application/json"]], 15000)
    if res.code = 200
        json = ParseJson(res.body)
        if type(json) = "roAssociativeArray" and type(json.account_qrs) = "roArray"
            for each q in json.account_qrs
                if items.count() >= 3 then exit for
                if type(q) = "roAssociativeArray"
                    png = ScStr(q.qr_png_url).Trim()
                    title = oneLine(q.title, 80)
                    if title <> "" and ScUrlOk(png, "^https://mysda[.]itulix[.]com/api/public/account-qrs/[A-Za-z0-9-]{1,64}/qr[.]png([?]v=[A-Za-z0-9]{1,40})?$")
                        ' 198 px: drawn 1:1 in the card's 222-px plate on a
                        ' 1080p screen (spec: &size= 128 to 1024).
                        if Instr(1, png, "?") > 0 then png = png + "&size=198" else png = png + "?size=198"
                        items.push({ label: oneLine(q.label, 40), title: title, body: oneLine(q.description, 160), png: png })
                    end if
                end if
            end for
        end if
    end if
    ? "[ScSiteTask] account-qrs <- "; res.code; " ("; items.count(); " cards)"
    return { items: items, status: res.code }
end function

function oneLine(v as dynamic, maxLen as integer) as string
    s = ScStr(v)
    s = s.Replace(Chr(13), " ").Replace(Chr(10), " ").Replace(Chr(9), " ").Trim()
    if Len(s) > maxLen then s = Left(s, maxLen - 1).Trim() + Chr(8230)
    return s
end function

function phoneOk(v as string) as boolean
    if Len(v) < 7 or Len(v) > 20 then return false
    if m.phoneRe = invalid then m.phoneRe = CreateObject("roRegex", "^[0-9+() .-]+$", "")
    return m.phoneRe.IsMatch(v)
end function

function emailOk(v as string) as boolean
    if Len(v) < 6 or Len(v) > 80 then return false
    if m.mailRe = invalid then m.mailRe = CreateObject("roRegex", "^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+[.][A-Za-z]{2,}$", "")
    return m.mailRe.IsMatch(v)
end function

function priceOk(v as string) as boolean
    if m.priceRe = invalid then m.priceRe = CreateObject("roRegex", "^[0-9]{1,4}([.][0-9]{2})?$", "")
    return m.priceRe.IsMatch(v)
end function
