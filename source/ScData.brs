' ============================================================================
' ScData.brs - reading the catalogue and the schedules, shared by the Tasks
' that build them and the screens that draw them.
'
' Feed facts (docs/design/data-brief.md, measured 2026-10-06):
'  * Logos are the only channel art: show them WHOLE on a light plate.
'  * Programme titles exist for the 3ABN family only; other channels return
'    hourly "Program" blocks, shown as "Live now · 3 PM hour", never "Program".
'  * Frame grabs exist only once a programme has started; later slots get a
'    logo card. Every frame card carries its channel's logo.
' ============================================================================

function ScStr(v as dynamic) as string
    if v = invalid then return ""
    t = type(v)
    if t = "roString" or t = "String" then return v
    if t = "roInteger" or t = "Integer" or t = "roInt" or t = "LongInteger" or t = "roLongInteger" then return v.toStr()
    if t = "roFloat" or t = "Float" or t = "roDouble" or t = "Double" then return Int(v).toStr()
    if t = "roBoolean" or t = "Boolean"
        if v then return "true"
        return "false"
    end if
    return ""
end function

' A node's children as an array (empty for invalid).
function ScChildren(node as dynamic) as object
    if node = invalid then return []
    return node.getChildren(-1, 0)
end function

' "3ABN TODAY BIBLE Q&A" -> "3ABN Today Bible Q&A". Words with a digit or an
' ampersand stay as they are (3ABN, Q&A); short joining words go lower case
' except first.
function ScTitleCase(s as string) as string
    small = { "a": 1, "an": 1, "and": 1, "at": 1, "by": 1, "for": 1, "from": 1, "in": 1, "of": 1, "on": 1, "or": 1, "the": 1, "to": 1, "with": 1 }
    keep = { "tv": "TV", "dvd": "DVD", "usa": "USA", "abn": "ABN", "llbn": "LLBN", "ii": "II", "iii": "III", "iv": "IV" }
    words = s.Trim().Split(" ")
    out = ""
    first = true
    for each w in words
        if w <> ""
            lw = LCase(w)
            hasDigit = false
            for i = 1 to Len(w)
                c = Asc(Mid(w, i, 1))
                if (c >= 48 and c <= 57) or c = 38 then hasDigit = true
            end for
            if hasDigit
                word = w
            else if keep.doesExist(lw)
                word = keep[lw]
            else if not first and small.doesExist(lw)
                word = lw
            else
                word = UCase(Left(lw, 1)) + Mid(lw, 2)
                ' Capitalise after a hyphen or an apostrophe-free slash.
                dash = Instr(1, word, "-")
                if dash > 0 and dash < Len(word) then word = Left(word, dash) + UCase(Mid(word, dash + 1, 1)) + Mid(word, dash + 2)
            end if
            if out <> "" then out = out + " "
            out = out + word
            first = false
        end if
    end for
    return out
end function

' A programme title fit to show, or "" when the feed only says "Program".
function ScCleanTitle(raw as dynamic) as string
    t = ScStr(raw).Trim()
    if t = "" then return ""
    u = UCase(t)
    if u = "PROGRAM" or u = "PROGRAMME" or u = "PROGRAMA" then return ""
    return ScTitleCase(t)
end function

' The language a channel is in, from its title (the feed has no language
' field). What matches nothing is English (all of Television, list 8).
function ScLangFor(title as string) as string
    t = LCase(title)
    if Instr(1, t, "minha") > 0 or Instr(1, t, "terceiro anjo") > 0 or Instr(1, t, "novo tempo") > 0 then return "Português"
    if Instr(1, t, "latino") > 0 or Instr(1, t, "mas tv") > 0 or Instr(1, t, "nuevo tiempo") > 0 or Instr(1, t, "vida mejor") > 0 then return "Español"
    if Instr(1, t, "franc") > 0 then return "Français"
    if Instr(1, t, "russia") > 0 then return "Russian"
    if Instr(1, t, "romanian") > 0 then return "Romanian"
    if Instr(1, t, "arabic") > 0 or Instr(1, t, "korean") > 0 or Instr(1, t, "chinese") > 0 or Instr(1, t, "south asia") > 0 then return "Asia"
    return "English"
end function

' The stream id in a getdvr URL: ...getdvr.php?id=3abn2_live
function ScStreamFromUrl(u as string) as string
    at = Instr(1, u, "id=")
    if at = 0 then return ""
    s = Mid(u, at + 3)
    amp = Instr(1, s, "&")
    if amp > 0 then s = Left(s, amp - 1)
    return s
end function

' ----------------------------------------------------------- render side --

' The three catalogue lists as one array, in catalogue order.
function ScAllChannels() as object
    out = []
    if m.global = invalid then return out
    for each root in [m.global.catTv, m.global.catLang]
        for each c in ScChildren(root)
            out.push(c)
        end for
    end for
    return out
end function

function ScChannelById(id as string) as dynamic
    if m.global = invalid then return invalid
    for each root in [m.global.catTv, m.global.catLang, m.global.catRadio]
        for each c in ScChildren(root)
            if c.id = id then return c
        end for
    end for
    return invalid
end function

function ScChannelByStream(stream as string) as dynamic
    if stream = "" or m.global = invalid then return invalid
    for each root in [m.global.catTv, m.global.catLang]
        for each c in ScChildren(root)
            if c.scStream = stream then return c
        end for
    end for
    return invalid
end function

' The loaded schedule node for a stream, or invalid.
function ScSched(stream as string) as dynamic
    if stream = "" or m.global = invalid or m.global.schedStore = invalid then return invalid
    for each s in ScChildren(m.global.schedStore)
        if s.id = stream then return s
    end for
    return invalid
end function

' Ask the scene for a channel's schedule (it loads each once per 20 min).
sub ScWantSched(channel as dynamic)
    if channel = invalid or m.global = invalid then return
    if channel.scStream = "" or channel.scDvr = "" then return
    m.global.schedWant = channel.scStream
end sub

' The programme on now in a schedule node, or invalid.
function ScOnNow(sched as dynamic) as dynamic
    if sched = invalid or sched.scToday = invalid then return invalid
    now = ScNowSecs()
    for each p in ScChildren(sched.scToday)
        if p.scStart <= now and now < p.scEnd then return p
    end for
    return invalid
end function

function ScNextAfter(sched as dynamic, prog as dynamic) as dynamic
    if sched = invalid or sched.scToday = invalid or prog = invalid then return invalid
    for each p in ScChildren(sched.scToday)
        if p.scStart >= prog.scEnd then return p
    end for
    return invalid
end function

' A programme's frame grab, or "" while it is too new to have one. For its
' first minutes the feed serves one shared grey "play" placeholder at the
' grab's own URL (same file for every channel: 6542 bytes, measured
' 2026-10-25), so a grab is used only once the programme has run 10 minutes.
function ScGrab(p as dynamic) as string
    if p = invalid then return ""
    if ScNowSecs() - p.scStart < 600 then return ""
    return p.scThumb
end function

' The picture for what is on now: its own grab once it has one, else the
' grab of the programme before it on the same channel - a real frame from
' minutes ago rather than an empty box (owner, 2026-10-28: the first row was
' "really dry" at the top of the hour, when every channel had just started).
function ScNowGrab(sched as dynamic, p as dynamic) as string
    g = ScGrab(p)
    if g <> "" or p = invalid or sched = invalid or sched.scToday = invalid then return g
    prev = invalid
    for each q in ScChildren(sched.scToday)
        if q.scStart >= p.scStart then exit for
        if q.scThumb <> "" then prev = q
    end for
    if prev = invalid then return ""
    return prev.scThumb
end function

' What a programme is called on screen: its title, else "3 PM hour".
function ScProgLabel(p as dynamic) as string
    if p = invalid then return ""
    if p.title <> "" then return p.title
    return ScHourText(p.scStart)
end function

' The "on now" line for a channel: "3ABN Today Bible Q&A · until 3:55",
' "Live now · 3 PM hour", or "Live now" before its schedule is in.
function ScOnNowLine(channel as dynamic) as string
    if channel = invalid then return ""
    p = ScOnNow(ScSched(channel.scStream))
    if p = invalid then return "Live now"
    if p.title = "" then return "Live now · " + ScHourText(p.scStart)
    return p.title + " · until " + ScClock(p.scEnd)
end function

' -------------------------------------------------------------- playback --

sub ScAddPlayFields(item as object, kind as string, rec as string)
    item.addFields({ scKind: kind, scStartAt: 0, scRec: rec })
    item.addField("scChannel", "node", false)
    item.addField("scProg", "node", false)
    item.addField("scList", "node", false)
    ' The live channel a recording was opened from in the live player: Back
    ' (or the end of the last recording) goes back to it.
    item.addField("scBackTo", "node", false)
end sub

' A play request for a channel, live (TV, Languages or Radio).
function ScLiveItem(channel as object) as object
    item = CreateObject("roSGNode", "ContentNode")
    ScAddPlayFields(item, "live", "")
    item.scChannel = channel
    if channel.scKind = "radio" then item.scKind = "radio"
    item.url = channel.url
    item.title = channel.title
    item.streamFormat = "hls"
    return item
end function

' A play request for a recording. list: a node whose children are the
' episodes to offer as "next" (newest first), or invalid.
function ScCatchupItem(prog as object, channel as dynamic, list as dynamic) as object
    item = CreateObject("roSGNode", "ContentNode")
    ScAddPlayFields(item, "catchup", prog.scRec)
    item.scChannel = channel
    item.scProg = prog
    item.scList = list
    item.url = prog.url
    item.title = ScProgLabel(prog)
    item.streamFormat = "hls"
    return item
end function

' ----------------------------------------------------------------- cards --

' One ScCard's content. kind: frame | logo | later | station | series
' f: { title, meta, thumb, logo, tag, tagLive, tagPos (tr | br), pct, w, h,
'      inside, action, ref, ref2 }
function ScCardNode(kind as string, f as object) as object
    n = CreateObject("roSGNode", "ContentNode")
    n.addFields({
        scCard: kind
        scMeta: ""
        scThumb: ""
        scLogo: ""
        scTag: ""
        scTagLive: false
        scTagPos: "tr"
        scPct: -1.0
        scW: 384
        scH: 216
        scInside: false
        scAction: ""
        scTick: 0
        scFocus: ""
    })
    ' Node fields by declaration: addFields cannot infer a type from invalid.
    n.addField("scRef", "node", false)
    n.addField("scRef2", "node", false)
    for each k in f
        v = f[k]
        if k = "title"
            n.title = v
        else if k = "meta"
            n.scMeta = v
        else if k = "thumb"
            n.scThumb = v
        else if k = "logo"
            n.scLogo = v
        else if k = "tag"
            n.scTag = v
        else if k = "tagLive"
            n.scTagLive = v
        else if k = "tagPos"
            n.scTagPos = v
        else if k = "pct"
            n.scPct = v
        else if k = "w"
            n.scW = v
        else if k = "h"
            n.scH = v
        else if k = "inside"
            n.scInside = v
        else if k = "action"
            n.scAction = v
        else if k = "ref"
            n.scRef = v
        else if k = "ref2"
            n.scRef2 = v
        end if
    end for
    return n
end function

' ----------------------------------------------------------------- films --

' A play request for a film (mysda.itulix.com, T16). It plays in the
' player's recording mode; scProg is a stand-in programme so the bar, the
' saved place and the title work as they do for a recording. url: the FREE
' film's hls_url, or the signed playlist /play gave (API 1.6.0: the
' signature is in the address, so no cookie or header goes with it).
function ScFilmItem(film as object, url as string) as object
    item = CreateObject("roSGNode", "ContentNode")
    ScAddPlayFields(item, "film", "film-" + film.scSlug)
    prog = CreateObject("roSGNode", "ContentNode")
    prog.title = film.title
    prog.url = url
    prog.addFields({ scStart: 0, scEnd: film.scDur, scRec: "film-" + film.scSlug, scStream: "", scThumb: film.scPoster })
    item.scProg = prog
    item.url = url
    item.title = film.title
    item.streamFormat = "hls"
    item.addFields({ scHeaders: [], scFilmLine: ScFilmLine(film) })
    return item
end function

' "Documentary · 2024 · 52 min" from what the film has.
function ScFilmLine(film as object) as string
    parts = []
    if film.scGenre <> "" then parts.push(film.scGenre)
    if film.scYear <> "" then parts.push(film.scYear)
    if film.scDur > 0 then parts.push(LCase(ScDurBadge(film.scDur)))
    return parts.Join(" · ")
end function

' "$4.99", "$10" (whole dollars without ".00") from cents; "" for none.
' The same on every mySDAtv platform (contract: mysdatv-api-1-5-contract).
function ScPrice(cents as integer) as string
    if cents <= 0 then return ""
    c = cents mod 100
    if c = 0 then return "$" + (cents \ 100).toStr()
    cs = c.toStr()
    if c < 10 then cs = "0" + cs
    return "$" + (cents \ 100).toStr() + "." + cs
end function

' A card on the Movies row of Movies & Series (T26; was Home's Films row).
' The tag is the price when the film is sold alone (API 1.6.0: a PAID film
' with price_cents); otherwise its length, as on a recording card. Never a
' "Free" label, and nothing for "only in the Movies pass" (owner,
' 2026-11-25: "Show ONly the Price if it has tag on it").
function ScFilmCard(film as object) as object
    tag = ""
    if film.scDur > 0 then tag = ScDurBadge(film.scDur)
    if film.scAccess = "PAID" and film.scPrice > 0 then tag = ScPrice(film.scPrice)
    return ScCardNode("frame", { w: 340, h: 191, thumb: film.scPoster, title: film.title, meta: ScFilmLine(film), tag: tag, action: "film", ref: film })
end function

' A card on the Series row of Movies & Series: OK opens the Series page
' (ScSeries). A series sold whole shows its price as the tag; the seasons
' then move to the line under the title.
function ScSeriesCard(s as object) as object
    tag = ScSeriesTag(s)
    meta = ScSeriesLine(s)
    price = ScSeriesPrice(s)
    if price <> ""
        if tag <> ""
            if meta <> "" then meta = meta + " · "
            meta = meta + LCase(tag)
        end if
        tag = price
    end if
    return ScCardNode("frame", { w: 340, h: 191, thumb: s.scPoster, title: s.title, meta: meta, tag: tag, action: "series2", ref: s })
end function

' The price of a PAID series sold whole, "" otherwise.
function ScSeriesPrice(s as object) as string
    if not s.hasField("scAccess") or s.scAccess <> "PAID" then return ""
    return ScPrice(s.scPrice)
end function

' "Drama · 2019–2024" from what the series has.
function ScSeriesLine(s as object) as string
    parts = []
    if s.scGenre <> "" then parts.push(s.scGenre)
    if s.scYear <> "" then parts.push(s.scYear)
    return parts.Join(" · ")
end function

' "2 SEASONS" / "8 EPISODES" for the card's tag.
function ScSeriesTag(s as object) as string
    if s.scSeasons > 1 then return s.scSeasons.toStr() + " SEASONS"
    if s.scEpisodes = 1 then return "1 EPISODE"
    if s.scEpisodes > 1 then return s.scEpisodes.toStr() + " EPISODES"
    return ""
end function

' An episode's card on the Series page: "E3 · Pilot", its length.
function ScEpisodeCard(ep as object) as object
    tag = ""
    if ep.scEnd > 0 then tag = ScDurBadge(ep.scEnd)
    n = ScCardNode("frame", { w: 384, h: 216, thumb: ep.scThumb, title: ep.scEpShort + " · " + ep.title, meta: ep.description, tag: tag, tagPos: "br", action: "episode2", ref: ep })
    n.scFocus = "glow"
    return n
end function

' A play request for an episode. url: a FREE episode's hls_url (ep.url), or
' the signed playlist /play gave a PAID one (never stored on the episode:
' it runs out; knowledge/shared/lazy-single-use-playback-grants). The
' episode node is its own programme (scStart 0, scEnd its length, scRec
' "ep-<slug>", scThumb, scLine), so the bar, the saved place and the title
' work as for a film; list = the season's loaded episodes, in watching
' order, for "next" (ScPlayer findNext).
function ScEpisodeItem(ep as object, list as dynamic, url as string) as object
    item = CreateObject("roSGNode", "ContentNode")
    ScAddPlayFields(item, "film", ep.scRec)
    item.scProg = ep
    item.scList = list
    item.url = url
    item.title = ep.title
    item.streamFormat = "hls"
    item.addFields({ scHeaders: [], scFilmLine: ep.scLine })
    return item
end function

' A link as text beside its code: "mysda.itulix.com/buy/pass".
function ScShortUrl(u as string) as string
    s = u
    for each pre in ["https://", "http://", "www."]
        if Left(LCase(s), Len(pre)) = pre then s = Mid(s, Len(pre) + 1)
    end for
    return s
end function

' A link from API data that reaches the screen or a QR: the WHOLE value must
' match the pattern (scheme, host, a plain path; no query, fragment, user,
' port, backslash or line break). Callers Trim() first; a line break is
' refused here too because PCRE's $ also matches before a final newline.
function ScUrlOk(v as string, pattern as string) as boolean
    if Instr(1, v, Chr(10)) > 0 or Instr(1, v, Chr(13)) > 0 then return false
    return CreateObject("roRegex", pattern, "").IsMatch(v)
end function

' A plain https://mysda.itulix.com/... page address (donate page_url,
' film page_url; review N4/N6).
function ScMysdaUrlOk(v as string) as boolean
    return ScUrlOk(v, "^https://mysda[.]itulix[.]com(/[A-Za-z0-9._/-]*)?$")
end function

' The words that point at the Account QR cards, only when there are cards
' (they come from the API and may be none; review C5).
function ScQrHint(words as string) as string
    q = m.global.accountQrs
    if type(q) = "roAssociativeArray" and type(q.items) = "roArray" and q.items.count() > 0 then return words
    return ""
end function

' A church's page on the website (GET /api/public/churches page_url, T26):
' the whole value https://mysda.itulix.com/churches/<slug>, nothing else.
function ScChurchPageOk(v as string) as boolean
    if Len(v) > 160 then return false
    return ScUrlOk(v, "^https://mysda[.]itulix[.]com/churches/[A-Za-z0-9][A-Za-z0-9-]{0,127}$")
end function

' Where a viewer subscribes: the web app (owner, Q6, 2026-11-23: no payment
' QR on the TV; send viewers to apps.mysdatv.com). From the operators'
' links.app setting when it came and passed its check, else the fixed one.
' Returned without "https://" and without a trailing "/", for reading.
function ScAppHostText() as string
    u = "https://apps.mysdatv.com/"
    s = m.global.siteSettings
    if type(s) = "roAssociativeArray" and ScStr(s.appUrl) <> "" then u = s.appUrl
    t = Mid(u, 9)
    if Right(t, 1) = "/" then t = Left(t, Len(t) - 1)
    return t
end function

' The steps on that site, measured 2026-11-23: log in, open any channel
' (/watch/<id>), "Purchase Required" -> the "Purchase Access" button opens
' the payment page. (Its Profile page can only cancel.)
function ScSubscribeText() as string
    return "Subscribe on " + ScAppHostText() + ": log in with this account, open any channel and choose Purchase Access. Then play the recording here again."
end function

' The Help dialog's words: support contacts from the site settings
' (operators edit them), or the website when none came.
function ScHelpText() as string
    s = m.global.siteSettings
    phones = []
    mail = ""
    if type(s) = "roAssociativeArray"
        if ScStr(s.phone) <> "" then phones.push(s.phone)
        if ScStr(s.phoneUS) <> "" then phones.push(s.phoneUS + " (toll-free in the US)")
        mail = ScStr(s.email)
    end if
    ways = []
    if phones.count() > 0 then ways.push("call " + phones.Join(" or "))
    if mail <> "" then ways.push("email " + mail)
    if ways.count() = 0 then return "Visit mysda.itulix.com for help with mySDAtv."
    return "For help with mySDAtv, " + ways.Join(", or ") + "."
end function

' The host of an https URL, lower case; "" for anything else (http, a
' relative path, user@host forms).
function ScHttpsHost(u as string) as string
    if LCase(Left(u, 8)) <> "https://" then return ""
    rest = Mid(u, 9)
    cut = Len(rest) + 1
    for each ch in ["/", "?", "#"]
        at = Instr(1, rest, ch)
        if at > 0 and at < cut then cut = at
    end for
    host = LCase(Left(rest, cut - 1))
    if Instr(1, host, "@") > 0 or Instr(1, host, ":") > 0 or host = "" then return ""
    return host
end function

' -------------------------------------------------------------- fixtures --

' DEV ONLY (T26): the films/series calls go to a fixture server on the PC,
' because the API has no films or series yet (2026-11-25). The manifest key
' sc_fixture_base="http://<ip>:<port>" is added to the packaged manifest by
' `tools/deploy.ps1 -Fixtures <base>` only, and is honoured only on a
' sideloaded channel (roAppInfo.IsDev). "" = off, always, in a store build.
function ScFixtureBase() as string
    if m.scFixtureBase <> invalid then return m.scFixtureBase
    m.scFixtureBase = ""
    ai = CreateObject("roAppInfo")
    if ai.IsDev()
        v = ai.GetValue("sc_fixture_base")
        if v <> invalid and ScUrlOk(v, "^http://[0-9]{1,3}([.][0-9]{1,3}){3}:[0-9]{2,5}$") then m.scFixtureBase = v
    end if
    return m.scFixtureBase
end function

' A picture or page from API data: an https mysda.itulix.com address (or,
' with fixtures on, one on the fixture server).
function ScMediaOk(u as string) as boolean
    if Instr(1, u, Chr(10)) > 0 or Instr(1, u, Chr(13)) > 0 then return false
    if ScHttpsHost(u) = "mysda.itulix.com" then return true
    f = ScFixtureBase()
    return f <> "" and Left(u, Len(f) + 1) = f + "/"
end function

' A playlist from API data: mysda.itulix.com/vod/... (spec: hls_url is
' /vod/<asset>/index.m3u8). With fixtures on, any https playlist (the
' fixture films play public test streams, and one short playlist from the
' fixture server itself).
function ScHlsOk(u as string) as boolean
    if Instr(1, u, Chr(10)) > 0 or Instr(1, u, Chr(13)) > 0 then return false
    ' No dot segments or backslashes: the path stays under /vod/ (review S2).
    if Instr(1, u, "/..") > 0 or Instr(1, u, "/.") > 0 or Instr(1, u, Chr(92)) > 0 or Instr(1, LCase(u), "%2e") > 0 then return false
    if ScHttpsHost(u) = "mysda.itulix.com" and Left(u, 29) = "https://mysda.itulix.com/vod/" then return true
    return ScFixtureBase() <> "" and (ScHttpsHost(u) <> "" or ScMediaOk(u))
end function
