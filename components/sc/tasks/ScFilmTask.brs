sub init()
    m.top.functionName = "work"
end sub

sub work()
    k = m.top.kind
    if k = "play"
        m.top.result = playFilm(m.top.film)
    else if k = "series"
        m.top.list = listSeries()
    else if k = "seriesDetail"
        m.top.result = seriesDetail(m.top.film)
    else if k = "episodes"
        listEpisodes(m.top.film, m.top.season, m.top.page)
    else
        m.top.list = listFilms()
    end if
    m.top.done = true
end sub

' Every page of a paged list (12, 24, 50 or 100 per page; a page past the
' end repeats the last, so the loop stops on paging.pages, never on an
' empty page). key: the list's name in the answer; build: makes one node or
' invalid. At most 10 pages (500 items).
function listAll(path as string, key as string, build as string) as object
    root = CreateObject("roSGNode", "ContentNode")
    page = 1
    pages = 1
    status = 0
    ok = true
    while page <= pages and page <= 10
        res = ScHttp("GET", ScCatalogBase() + path + "?per_page=50&page=" + page.toStr(), "", [["Accept", "application/json"]], 15000)
        status = res.code
        ok = false
        if res.code <> 200 then exit while
        json = ParseJson(res.body)
        if type(json) <> "roAssociativeArray" or type(json[key]) <> "roArray" then exit while
        ok = true
        for each f in json[key]
            if build = "film" then n = toFilm(f) else n = toSeries(f)
            if n <> invalid then root.appendChild(n)
        end for
        if type(json.paging) = "roAssociativeArray" then pages = Int(Val(ScStr(json.paging.pages)))
        page = page + 1
    end while
    ? "[ScFilmTask] "; key; " <- "; status; " ("; root.getChildCount(); ")"
    ' ok: every page asked for answered (Movies & Series tells "none yet"
    ' from "couldn't reach").
    m.top.result = { ok: ok, status: status }
    return root
end function

function listSeries() as object
    return listAll("/public/series", "series", "series")
end function

function toSeries(s as dynamic) as dynamic
    if type(s) <> "roAssociativeArray" then return invalid
    slug = ScStr(s.slug).Trim()
    title = ScStr(s.title).Trim()
    if not slugOk(slug) or title = "" then return invalid
    poster = ScStr(s.poster_url).Trim()
    if not ScMediaOk(poster) then poster = ""
    page = ScStr(s.page_url).Trim()
    if Len(page) > 120 or not ScMysdaUrlOk(page) then page = ""
    ' API 1.6.0: a PAID series is bought whole (price_cents) or watched with
    ' the Movies pass; its episodes say for themselves (a PAID series can
    ' hold FREE episodes).
    access = "FREE"
    if UCase(ScStr(s.access)) = "PAID" then access = "PAID"
    price = -1
    if access = "PAID" then price = priceOf(s.price_cents)
    buy = ""
    if access = "PAID" then buy = buyUrl(s.buy_url)
    n = CreateObject("roSGNode", "ContentNode")
    n.title = title
    n.description = ScStr(s.description).Trim()
    n.addFields({ scSlug: slug, scYear: ScStr(s.year).Trim(), scGenre: ScStr(s.genre).Trim(), scPoster: poster, scSeasons: toInt(s.season_count), scEpisodes: toInt(s.episode_count), scPage: page, scAccess: access, scPrice: price, scBuy: buy })
    return n
end function

' price_cents: whole US cents above 0, else -1 (free, or only in the Movies
' pass: no price shown).
function priceOf(v as dynamic) as integer
    ' A number only (a string or a boolean is no price).
    t = type(v)
    if v = invalid or t = "roString" or t = "String" or t = "roBoolean" or t = "Boolean" then return -1
    s = ScStr(v)
    if s = "" or Len(s) > 7 then return -1
    c = Int(Val(s))
    if c <= 0 then return -1
    return c
end function

' A buy page from API data, shown as a QR code: only a plain
' https://mysda.itulix.com/... address (knowledge/shared/qr-payload-needs-link-grade-validation).
function buyUrl(v as dynamic) as string
    u = ScStr(v).Trim()
    if Len(u) > 160 or not ScMysdaUrlOk(u) then return ""
    return u
end function

function toInt(v as dynamic) as integer
    if v = invalid then return 0
    n = Int(Val(ScStr(v)))
    if n < 0 then return 0
    return n
end function

' GET /public/series/{slug}: the seasons that have episodes to watch.
function seriesDetail(series as dynamic) as object
    out = { ok: false, status: 0, gen: m.top.gen, seasons: [] }
    if series = invalid or not slugOk(ScStr(series.scSlug)) then return out
    res = ScHttp("GET", ScCatalogBase() + "/public/series/" + series.scSlug, "", [["Accept", "application/json"]], 15000)
    out.status = res.code
    if res.code = 200
        json = ParseJson(res.body)
        if type(json) = "roAssociativeArray" and type(json.series) = "roAssociativeArray"
            out.ok = true
            if type(json.series.seasons) = "roArray"
                for each s in json.series.seasons
                    if type(s) = "roAssociativeArray"
                        num = toInt(s.season)
                        cnt = toInt(s.episode_count)
                        if num >= 1 and num <= 999 and cnt > 0 then out.seasons.push({ season: num, count: cnt })
                    end if
                end for
            end if
        end if
    end if
    ? "[ScFilmTask] series "; series.scSlug; " <- "; res.code; " ("; out.seasons.count(); " seasons)"
    return out
end function

' GET /public/series/{slug}/episodes?season=N&page=P (50 a page).
sub listEpisodes(series as dynamic, season as integer, page as integer)
    root = CreateObject("roSGNode", "ContentNode")
    out = { ok: false, status: 0, gen: m.top.gen, season: season, asked: page, page: page, pages: 0, total: 0 }
    if series <> invalid and slugOk(ScStr(series.scSlug)) and season >= 1
        if page < 1 then page = 1
        url = ScCatalogBase() + "/public/series/" + series.scSlug + "/episodes?season=" + season.toStr() + "&per_page=50&page=" + page.toStr()
        res = ScHttp("GET", url, "", [["Accept", "application/json"]], 15000)
        out.status = res.code
        if res.code = 200
            json = ParseJson(res.body)
            if type(json) = "roAssociativeArray" and type(json.episodes) = "roArray" and type(json.paging) = "roAssociativeArray"
                out.ok = true
                out.page = toInt(json.paging.page)
                ' Missing or 0 (spec says required): the page asked for.
                if out.page < 1 then out.page = page
                out.pages = toInt(json.paging.pages)
                out.total = toInt(json.paging.total)
                dropped = 0
                for each e in json.episodes
                    n = toEpisode(e, series)
                    if n <> invalid then root.appendChild(n) else dropped = dropped + 1
                end for
                if dropped > 0 then ? "[ScFilmTask] "; dropped; " episodes dropped (no slug, title or playable hls_url)"
            end if
        end if
        ? "[ScFilmTask] episodes "; series.scSlug; " s"; season; " p"; page; " <- "; res.code; " ("; root.getChildCount(); "; page "; out.page; "/"; out.pages; ")"
    end if
    m.top.list = root
    m.top.result = out
end sub

' A FREE episode plays its hls_url (only mysda's own playlists; without one
' it is dropped). A PAID one (API 1.6.0) has none: it plays through /play,
' like a paid film, and is bought with its series or the Movies pass.
function toEpisode(e as dynamic, series as object) as dynamic
    if type(e) <> "roAssociativeArray" then return invalid
    slug = ScStr(e.slug).Trim()
    if not slugOk(slug) then return invalid
    access = UCase(ScStr(e.access))
    hls = ScStr(e.hls_url).Trim()
    if access = "PAID"
        hls = ""
    else
        access = "FREE"
        if not ScHlsOk(hls) then return invalid
    end if
    buy = ""
    buyPrice = -1
    if access = "PAID"
        buy = buyUrl(e.buy_url)
        if buy = "" then buy = series.scBuy
        ' Bought with its series: the series' price (none when pass-only).
        if series.hasField("scPrice") then buyPrice = series.scPrice
    end if
    se = toInt(e.season)
    ep = toInt(e.episode)
    title = ScStr(e.title).Trim()
    if title = "" then title = "Episode " + ep.toStr()
    ' null = use the series' poster (spec).
    poster = ScStr(e.poster_url).Trim()
    if not ScMediaOk(poster) then poster = series.scPoster
    dur = toInt(e.duration_s)
    short = "S" + se.toStr() + " E" + ep.toStr()
    parts = [series.title, "Season " + se.toStr() + ", episode " + ep.toStr()]
    if dur > 0 then parts.push(LCase(ScDurBadge(dur)))
    n = CreateObject("roSGNode", "ContentNode")
    n.title = title
    n.description = ScStr(e.description).Trim()
    n.url = hls
    n.addFields({ scSlug: slug, scSeason: se, scEpisode: ep, scEpShort: short, scLine: parts.Join(" · "), scStart: 0, scEnd: dur, scRec: "ep-" + slug, scStream: "", scThumb: poster, scAccess: access, scBuy: buy, scBuyPrice: buyPrice, scSeriesTitle: series.title })
    return n
end function

' A slug comes from the API and goes into a URL path: letters, digits and
' hyphens only, or the film is not offered (KB urltransfer-follows-redirects:
' validate every path segment taken from data).
function slugOk(s as string) as boolean
    if m.slugRe = invalid then m.slugRe = CreateObject("roRegex", "^[a-z0-9][a-z0-9-]{0,127}$", "i")
    return m.slugRe.IsMatch(s)
end function

' GET mysda.itulix.com/api/public/films, every page (12, 24, 50 or 100 per
' page; a page past the end repeats the last). Published, processed films
' marked "Show in apps", in the operators' order. Empty today (2026-11-25).
function listFilms() as object
    return listAll("/public/films", "films", "film")
end function

function toFilm(f as dynamic) as dynamic
    if type(f) <> "roAssociativeArray" then return invalid
    slug = ScStr(f.slug).Trim()
    title = ScStr(f.title).Trim()
    if not slugOk(slug) or title = "" then return invalid
    access = UCase(ScStr(f.access))
    if access <> "FREE" and access <> "PAID" then return invalid
    hls = ScStr(f.hls_url).Trim()
    ' A free film plays its hls_url; only a mysda /vod/ playlist is used
    ' (else the scene asks /play, which redirects to it).
    if access = "FREE" and not ScHlsOk(hls) then hls = ""
    ' Posters are mysda media (spec: /api/media/<id>/file); no other host
    ' gets a request from this Roku (review S1; the dev fixture server
    ' aside, ScMediaOk).
    poster = ScStr(f.poster_url).Trim()
    if not ScMediaOk(poster) then poster = ""
    ' API 1.6.0: a price only for a PAID film sold alone; a PAID film with
    ' none is only in the Movies pass.
    price = -1
    buy = ""
    if access = "PAID"
        price = priceOf(f.price_cents)
        buy = buyUrl(f.buy_url)
    end if
    dur = 0
    if f.duration_s <> invalid then dur = Int(Val(ScStr(f.duration_s)))
    n = CreateObject("roSGNode", "ContentNode")
    n.title = title
    n.description = ScStr(f.description).Trim()
    ' Only a plain mysda page address (review N6).
    page = ScStr(f.page_url).Trim()
    if Len(page) > 120 or not ScMysdaUrlOk(page) then page = ""
    n.addFields({ scSlug: slug, scYear: ScStr(f.year).Trim(), scGenre: ScStr(f.genre).Trim(), scPoster: poster, scDur: dur, scAccess: access, scPrice: price, scHls: hls, scPage: page, scBuy: buy })
    return n
end function

' GET /api/films/{slug}/play?format=json (API 1.6.0; a film's slug or an
' episode's). This is also how the app learns whether the viewer may watch
' a PAID item: the endpoint decides, never the app.
'   200 { hls_url, expires_at }: play it (a paid playlist is signed in its
'       address for 6 h, no cookie; asked again on every open).
'   401 SIGN_IN_REQUIRED (no token, or it ran out) / 403 PURCHASE_REQUIRED:
'       { error{code,message}, buy_url, pass_url, pass_price_cents } for the
'       buy popup.
'   404 not found; 503 VOD_LOCK_OFF (paid videos can't play right now).
' Only a mysda-issued token goes, and only to mysda: an old wchupload
' session's token never reaches mysda (review C1 of the rewrite, ScNet), and
' with fixtures on the fixture server decides by its own state and gets no
' token (review-1 S1).
function playFilm(film as dynamic) as object
    out = { ok: false, reason: "error", status: 0, url: "", gen: m.top.gen, hadToken: false, buyUrl: "", passUrl: "", passPrice: -1 }
    if film = invalid or not slugOk(ScStr(film.scSlug))
        out.reason = "missing"
        return out
    end if
    h = [["Accept", "application/json"]]
    auth = ScReadAuth()
    if auth <> invalid and ScFixtureBase() = "" and ScAuthIsMysda(auth)
        h.push(["Authorization", "Bearer " + auth.accessToken])
        out.hadToken = true
    end if
    res = ScHttp("GET", ScCatalogBase() + "/films/" + film.scSlug + "/play?format=json", "", h, 20000)
    out.status = res.code
    json = invalid
    if res.code >= 200 and Left(res.body, 1) = "{" then json = ParseJson(res.body)
    if type(json) <> "roAssociativeArray" then json = {}
    ? "[ScFilmTask] play "; film.scSlug; " <- "; res.code
    if res.code = 200
        u = ScStr(json.hls_url).Trim()
        if ScHlsOk(u)
            out.ok = true
            out.reason = ""
            out.url = u
        end if
        return out
    end if
    if res.code = 401 or res.code = 403
        out.buyUrl = buyUrl(json.buy_url)
        out.passUrl = buyUrl(json.pass_url)
        out.passPrice = priceOf(json.pass_price_cents)
        if res.code = 403
            out.reason = "buy"
        else
            ' The session is NOT cleared here (review-1 C1): /play was never
            ' measured with a valid token, so the scene asks /account/me
            ' (hadToken), which clears only a session mysda itself refuses.
            out.reason = "signIn"
        end if
    else if res.code = 404
        out.reason = "missing"
    else if res.code = 503
        out.reason = "lockOff"
    else if res.code <= 0
        out.reason = "network"
    end if
    return out
end function
