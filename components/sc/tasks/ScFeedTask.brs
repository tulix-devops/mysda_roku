sub init()
    m.top.functionName = "work"
end sub

' One list: the streams from the wchupload catalogue (the only place that
' has them; mysda's /public/channels has no stream addresses, spec 1.1.0),
' then the operators' order, names and labels from mysda.itulix.com joined
' on by name (T16). The order comes from the registry cache that the last
' kind "order" run wrote, so mysda never holds up boot (review C2): with no
' cache yet (the first launch) the list is wchupload's alone, as before.
sub work()
    kind = m.top.kind
    if kind = "order"
        refreshOrder()
        m.top.done = true
        return
    end if
    listId = "8"
    category = "television"
    if kind = "lang"
        listId = "9"
        category = "languages"
    end if
    if kind = "radio"
        listId = "10"
        category = "radio"
    end if
    url = ScApiBase() + "/content/" + listId + "/list?limit=200"

    chans = []
    status = 0
    ' One retry: a cold network at power-on drops the first request often
    ' enough to matter, and an empty catalogue strands the whole channel.
    for attempt = 1 to 2
        res = ScHttp("GET", url, "", [["Accept", "application/json"]], 15000)
        status = res.code
        if res.code = 200 or res.code = 206
            json = ParseJson(res.body)
            if json <> invalid and type(json.data) = "roArray"
                for each item in json.data
                    c = toChannel(item, kind)
                    if c <> invalid then chans.push(c)
                end for
            end if
        end if
        if chans.count() > 0 then exit for
    end for

    ordered = chans
    matched = -1
    if chans.count() > 0
        pub = readOrder(category)
        if pub <> invalid
            joined = joinPublic(chans, pub)
            ordered = joined.list
            matched = joined.matched
        end if
    end if

    root = CreateObject("roSGNode", "ContentNode")
    n = 0
    for each c in ordered
        c.scIndex = n
        c.scLang = ScLangFor(c.title)
        root.appendChild(c)
        n = n + 1
    end for
    ok = (n > 0)
    ? "[ScFeedTask] "; kind; " <- "; status; " ("; n; " channels; mysda order matched "; matched; ")"

    m.top.result = root
    m.top.ok = ok
    m.top.status = status
    m.top.done = true
end sub

' kind "order", after boot: every category's operator order from mysda into
' the registry (names and labels only, about 2 KB). A category that does not
' answer properly keeps its old cache.
sub refreshOrder()
    sec = CreateObject("roRegistrySection", "mysda")
    for each category in ["television", "languages", "radio"]
        pub = fetchPublic(category)
        if pub <> invalid and pub.count() > 0
            rows = []
            for each p in pub
                rows.push([ScStr(p.name).Trim(), ScStr(p.meta).Trim()])
            end for
            sec.Write("order." + category, FormatJson(rows))
            ? "[ScFeedTask] order "; category; " cached ("; rows.count(); ")"
        end if
    end for
    sec.Flush()
end sub

' The cached order as [{name, meta}], or invalid when there is none.
function readOrder(category as string) as dynamic
    sec = CreateObject("roRegistrySection", "mysda")
    if not sec.Exists("order." + category) then return invalid
    rows = ParseJson(sec.Read("order." + category))
    if type(rows) <> "roArray" then return invalid
    out = []
    for each r in rows
        if type(r) = "roArray" and r.count() >= 2 then out.push({ name: ScStr(r[0]), meta: ScStr(r[1]) })
    end for
    if out.count() = 0 then return invalid
    return out
end function

' GET mysda.itulix.com/api/public/channels?category=..., every page.
' invalid when it does not answer properly (the caller keeps the old cache).
function fetchPublic(category as string) as dynamic
    out = []
    page = 1
    pages = 1
    while page <= pages and page <= 5
        res = ScHttp("GET", ScMysdaBase() + "/public/channels?per_page=100&category=" + category + "&page=" + page.toStr(), "", [["Accept", "application/json"]], 10000)
        if res.code <> 200 then return invalid
        json = ParseJson(res.body)
        if type(json) <> "roAssociativeArray" or type(json.channels) <> "roArray" then return invalid
        for each ch in json.channels
            if type(ch) = "roAssociativeArray" and ScStr(ch.name).Trim() <> "" then out.push(ch)
        end for
        if type(json.paging) = "roAssociativeArray" then pages = Int(Val(ScStr(json.paging.pages)))
        page = page + 1
    end while
    return out
end function

' The operators' order and names, the catalogue's streams. A channel is
' matched on its name with case, spaces and punctuation ignored ("Hope
' Channel" = "HopeChannel"). A catalogue channel mysda does not list stays,
' at the end, under its catalogue name: a playable channel is never lost.
' Logos stay the catalogue's: the card colours (ScBrandTable) are tuned to
' those pictures by catalogue id. pub: [{name, meta}] from readOrder().
function joinPublic(chans as object, pub as object) as object
    byKey = {}
    for i = 0 to chans.count() - 1
        k = nameKey(chans[i].title)
        if k <> "" and not byKey.doesExist(k) then byKey[k] = i
    end for
    used = {}
    list = []
    for each p in pub
        k = nameKey(ScStr(p.name))
        if byKey.doesExist(k)
            i = byKey[k]
            if not used.doesExist(i.toStr())
                used[i.toStr()] = true
                c = chans[i]
                c.title = ScStr(p.name).Trim()
                c.scMeta = ScStr(p.meta)
                list.push(c)
            end if
        end if
    end for
    matched = list.count()
    for i = 0 to chans.count() - 1
        if not used.doesExist(i.toStr()) then list.push(chans[i])
    end for
    return { list: list, matched: matched }
end function

function nameKey(s as string) as string
    if m.keyRe = invalid then m.keyRe = CreateObject("roRegex", "[^a-z0-9]", "")
    return m.keyRe.ReplaceAll(LCase(s), "")
end function

function toChannel(item as object, kind as string) as dynamic
    if type(item) <> "roAssociativeArray" then return invalid
    url = ""
    if item.sources <> invalid and item.sources.primary <> invalid then url = ScStr(item.sources.primary)
    if url = "" then return invalid
    logo = ""
    if item.images <> invalid
        logo = ScStr(item.images.banner)
        if logo = "" then logo = ScStr(item.images.poster)
        if logo = "" then logo = ScStr(item.images.thumbnail)
    end if
    dvr = ScStr(item.dvr_url)
    stream = ScStreamFromUrl(dvr)
    ' attributes { "": ["200", "<stream id>", "1", "21"] } carries it too.
    if stream = "" and item.attributes <> invalid
        a = item.attributes.Lookup("")
        if type(a) = "roArray" and a.count() > 1 then stream = ScStr(a[1])
    end if
    title = ScStr(item.title).Trim()

    c = CreateObject("roSGNode", "ContentNode")
    c.id = ScStr(item.id)
    c.title = title
    c.url = url
    c.streamFormat = "hls"
    c.addFields({ scLogo: logo, scDvr: dvr, scStream: stream, scKind: kind, scLang: "", scIndex: 0, scMeta: "" })
    return c
end function
