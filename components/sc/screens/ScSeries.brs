' ============================================================================
' ScSeries.brs - a series' page (T26). Two focus zones: "seasons" (the pills)
' and "episodes" (the row).
' ============================================================================

sub init()
    ScEnsureGlobals()
    m.t = ScTheme()
    ScPaint(m.top, [["fadeBottom", "blendColor", "cScrim"]])
    m.backdrop = m.top.findNode("backdrop")
    m.poster = m.top.findNode("poster")
    m.seasonsGroup = m.top.findNode("seasons")
    m.rows = m.top.findNode("rows")
    m.note = m.top.findNode("note")
    m.nameLabel = m.top.findNode("name")
    m.metaLabel = m.top.findNode("meta")
    m.countsLabel = m.top.findNode("counts")
    m.descLabel = m.top.findNode("desc")

    plate = m.top.findNode("plate")
    plate.uri = ScShape("r22")
    plate.blendColor = m.t.cSurface
    sh = m.top.findNode("plateShadow")
    sh.uri = ScShape("shadow14")
    sh.blendColor = "0x000000B0"
    sh.translation = [184 - 36, 130 - 36 + 30]
    sh.width = 426 + 72
    sh.height = 240 + 72
    m.nameLabel.font = ScFont(m.t.fXB, 64)
    m.nameLabel.color = m.t.cText
    m.metaLabel.font = ScFont(m.t.fXB, 20)
    m.metaLabel.color = m.t.cText2
    m.countsLabel.font = ScFont(m.t.fSemi, 25)
    m.countsLabel.color = m.t.cText1
    m.descLabel.font = ScFont(m.t.fSemi, 24)
    m.descLabel.color = m.t.cText2
    m.note.font = ScFont(m.t.fSemi, 24)
    m.note.color = m.t.cText2

    ScInitRowList(m.rows, 494)
    m.rows.numRows = 1
    m.rows.observeField("rowItemSelected", "onCardSelected")
    m.top.observeField("focusedChild", "onFocusChild")
    m.seasonTimer = m.top.findNode("seasonTimer")
    m.seasonTimer.observeField("fire", "onSeasonTimer")
    m.retryTimer = m.top.findNode("retryTimer")
    m.retryTimer.observeField("fire", "onRetryTimer")
    m.drawnSeason = ""

    m.gen = 0
    m.zone = "seasons"
    m.pills = []
    m.seasons = []
    m.seasonIdx = 0
    m.cache = {}
    m.state = ""
    m.task = invalid
    m.landed = false
end sub

' ----------------------------------------------------------------- open --

sub onSeries()
    s = m.top.series
    m.gen = m.gen + 1
    m.task = invalid
    m.seasonTimer.control = "stop"
    m.retryTimer.control = "stop"
    m.drawnSeason = ""
    m.cache = {}
    m.seasons = []
    m.seasonIdx = 0
    m.zone = "seasons"
    m.landed = false
    m.rows.content = invalid
    m.rows.visible = false
    if s = invalid then return
    m.nameLabel.text = s.title
    parts = ["SERIES"]
    if s.scGenre <> "" then parts.push(UCase(s.scGenre))
    if s.scYear <> "" then parts.push(s.scYear)
    m.metaLabel.text = parts.Join("  ·  ")
    counts = countsText(s.scSeasons, s.scEpisodes)
    ' A series sold whole: its price (API 1.6.0; never a "Free" label).
    price = ScSeriesPrice(s)
    if price <> ""
        if counts <> "" then counts = counts + " · "
        counts = counts + price
    end if
    m.countsLabel.text = counts
    m.descLabel.text = s.description
    m.poster.uri = s.scPoster
    m.backdrop.uri = s.scPoster
    m.backdrop.visible = (s.scPoster <> "")
    loadDetail()
end sub

' The page closed: no timer keeps asking for it (review-2 N1). A season
' whose later page is still missing is asked again when it shows next.
sub onActive()
    if m.top.active then return
    m.seasonTimer.control = "stop"
    m.retryTimer.control = "stop"
end sub

function countsText(seasons as integer, episodes as integer) as string
    parts = []
    if seasons = 1 then parts.push("1 season")
    if seasons > 1 then parts.push(seasons.toStr() + " seasons")
    if episodes = 1 then parts.push("1 episode")
    if episodes > 1 then parts.push(episodes.toStr() + " episodes")
    return parts.Join(" · ")
end function

sub loadDetail()
    m.state = "loading"
    drawPills([])
    showNote("Loading seasons" + Chr(8230))
    m.task = ask("seriesDetail", 0, 1, "onDetail")
end sub

function ask(kind as string, season as integer, page as integer, handler as string) as object
    task = CreateObject("roSGNode", "ScFilmTask")
    task.kind = kind
    task.film = m.top.series
    task.season = season
    task.page = page
    task.gen = m.gen
    task.observeField("done", handler)
    task.control = "RUN"
    return task
end function

sub onDetail(msg as object)
    task = msg.getRoSGNode()
    res = task.result
    if type(res) <> "roAssociativeArray" or res.gen <> m.gen then return
    m.task = invalid
    if res.ok <> true
        if res.status = 404
            m.state = "gone"
            drawPills([])
            showNote("This series isn't available any more.")
        else
            failed()
        end if
        return
    end if
    m.seasons = res.seasons
    if m.seasons.count() = 0
        m.state = "empty"
        drawPills([])
        showNote("No episodes to watch yet.")
        return
    end if
    m.state = "ready"
    labels = []
    for each se in m.seasons
        labels.push("Season " + skey(se.season))
    end for
    m.seasonIdx = 0
    drawPills(labels)
    loadSeason()
end sub

' The network (or the server) failed: one "Try again" pill, focused.
sub failed()
    m.state = "error"
    drawPills(["Try again"])
    showNote("Couldn't reach mySDAtv. Check the connection, then choose Try again.")
    m.zone = "seasons"
    if m.top.isInFocusChain() then m.seasonsGroup.setFocus(true)
    paintPills()
end sub

' --------------------------------------------------------------- season --

sub loadSeason()
    se = m.seasons[m.seasonIdx]
    key = skey(se.season)
    c = m.cache[key]
    if c <> invalid and c.root.getChildCount() > 0
        drawEpisodes()
        nextPage()
        return
    end if
    m.cache[key] = { root: CreateObject("roSGNode", "ContentNode"), page: 0, pages: 1, failed: false, retries: 0, loading: true, total: se.count }
    m.rows.content = invalid
    m.rows.visible = false
    showNote("Loading episodes" + Chr(8230))
    m.task = ask("episodes", Int(se.season), 1, "onEpisodes")
end sub

sub onEpisodes(msg as object)
    task = msg.getRoSGNode()
    res = task.result
    if type(res) <> "roAssociativeArray" or res.gen <> m.gen then return
    m.task = invalid
    c = m.cache[skey(res.season)]
    if c = invalid then return
    c.loading = false
    if res.ok <> true
        ' A later page that failed is asked again 30 s on (retryTimer): never
        ' in a loop, never a dead end; the row title says "50 of 62" meanwhile
        ' (KB list-lookahead).
        c.failed = true
        if res.asked > 1
            ' Five quiet retries at most (review-2 N1).
            c.retries = c.retries + 1
            m.retryTimer.control = "stop"
            if c.retries <= 5 and m.top.active then m.retryTimer.control = "start"
            if isShown(res.season) then drawEpisodes()
            return
        end if
        if res.page <= 1
            if res.status = 400 or res.status = 404
                showNote("No episodes to watch in this season.")
            else
                showNote("Couldn't load the episodes. Press OK on the season to try again.")
            end if
            ' A first page that failed is asked again on the next visit.
            m.cache.Delete(skey(res.season))
        end if
        return
    end if
    ' The page asked for, or the list changed under us (the API repeats the
    ' last page for one past the end): stop rather than add episodes twice
    ' (review C10).
    if res.page <> res.asked
        c.pages = c.page
        c.total = c.root.getChildCount()
        if isShown(res.season) then drawEpisodes()
        return
    end if
    c.failed = false
    for each ep in ScChildren(task.list)
        c.root.appendChild(ep)
    end for
    c.page = res.page
    c.pages = res.pages
    if res.total > 0 then c.total = res.total
    ' Only the season on show is drawn; another's answer just fills its cache.
    if isShown(res.season) then drawEpisodes()
    nextPage()
end sub

function isShown(season as dynamic) as boolean
    return m.seasons.count() > 0 and Int(m.seasons[m.seasonIdx].season) = Int(season)
end function

' The rest of the season loads in the background, a page as each lands, ten
' pages (500 episodes) at most: so the row and the player's back-to-back
' "next" never stop at the end of a page (review C2). The last-page stop
' comes first (knowledge/dev-roku/list-lookahead-recheck-on-page-land-and-last-page-stop).
sub nextPage()
    if m.seasons.count() = 0 then return
    se = m.seasons[m.seasonIdx]
    c = m.cache[skey(se.season)]
    if c = invalid or c.loading or c.page < 1 or c.page >= c.pages or c.page >= 10 then return
    c.loading = true
    m.task = ask("episodes", Int(se.season), c.page + 1, "onEpisodes")
end sub

sub onRetryTimer()
    if m.state = "ready" then nextPage()
end sub

sub drawEpisodes()
    se = m.seasons[m.seasonIdx]
    c = m.cache[skey(se.season)]
    if c = invalid then return
    cards = []
    for each ep in ScChildren(c.root)
        cards.push(ScEpisodeCard(ep))
    end for
    if cards.count() = 0
        m.rows.content = invalid
        m.rows.visible = false
        showNote("No episodes to watch in this season.")
        return
    end if
    n = Int(c.total)
    if n < cards.count() then n = cards.count()
    title = "Season " + skey(se.season) + " · " + n.toStr() + " episodes"
    if n = 1 then title = "Season " + skey(se.season) + " · 1 episode"
    ' A later page that failed: say how many are here (review C3).
    if c.failed and cards.count() < n then title = "Season " + skey(se.season) + " · " + cards.count().toStr() + " of " + n.toStr() + " episodes"
    fresh = (m.drawnSeason <> skey(se.season))
    m.drawnSeason = skey(se.season)
    ScApplyRows(m.rows, [{ title: title, items: cards, w: 384, h: 292, gap: 90 }])
    ' Another season starts at its first episode, not at the old one's place.
    if fresh then m.rows.jumpToRowItem = [0, 0]
    m.note.visible = false
    if m.zone = "episodes" and m.top.isInFocusChain() then m.rows.setFocus(true)
    ' The page opens on the first episode once there is one.
    if not m.landed and m.top.isInFocusChain()
        m.landed = true
        toZone("episodes")
    end if
end sub

' The cache key of a season number (an AA field may read back as a Double;
' knowledge/dev-roku/node-fields-read-back-as-double).
function skey(n as dynamic) as string
    return Int(n).toStr()
end function

sub onSeasonTimer()
    if m.state = "ready" then loadSeason()
end sub

' --------------------------------------------------------------- pills --

sub drawPills(labels as object)
    m.seasonsGroup.removeChildrenIndex(m.seasonsGroup.getChildCount(), 0)
    m.pills = []
    x = 0
    for each text in labels
        p = m.seasonsGroup.createChild("ScPill")
        p.h = 64
        p.fontSize = 24
        p.text = text
        p.translation = [x, 0]
        x = x + p.w + 20
        m.pills.push(p)
    end for
    if m.seasonIdx > m.pills.count() - 1 then m.seasonIdx = 0
    paintPills()
end sub

' The season on show stays white (selected) while focus is on the row.
' Many seasons: the row of pills slides left so the chosen one stays inside
' the title-safe width (x 184 to 1736); pills passed slide under the left
' fade, as the cards do (review C1).
sub paintPills()
    lit = m.top.isInFocusChain() and m.zone = "seasons"
    for i = 0 to m.pills.count() - 1
        m.pills[i].lit = (lit and i = m.seasonIdx)
        m.pills[i].selected = (m.state = "ready" and i = m.seasonIdx and not m.pills[i].lit)
    end for
    shift = 0
    if m.pills.count() > 0
        p = m.pills[m.seasonIdx]
        right = p.translation[0] + p.w
        if right > 1736 - 184 then shift = right - (1736 - 184)
    end if
    m.seasonsGroup.translation = [184 - shift, 404]
end sub

sub showNote(text as string)
    m.note.text = text
    m.note.visible = true
end sub

' ----------------------------------------------------------------- focus --

sub onFocusChild()
    if m.top.hasFocus()
        ' Focus arrives on the page: the row if it has episodes, else the
        ' pills.
        if m.zone = "episodes" and m.rows.visible
            m.rows.setFocus(true)
        else
            m.zone = "seasons"
        end if
    end if
    paintPills()
end sub

sub toZone(z as string)
    if z = "episodes" and not m.rows.visible then return
    m.zone = z
    ' The pills' own Group takes focus, never m.top: setFocus on an ancestor
    ' of the focused row is a no-op, focus stayed in the row and the row ate
    ' Left/Right (device, T26; knowledge/dev-roku/setfocus-on-ancestor-does-not-reclaim).
    if z = "episodes" then m.rows.setFocus(true) else m.seasonsGroup.setFocus(true)
    paintPills()
    ScFocusChanged()
end sub

' OK on an episode plays it; the season's loaded episodes go with it as the
' "next" list (ScPlayer). A PAID one goes through the scene's /play gate
' (it plays if bought, else the buy popup; API 1.6.0).
sub onCardSelected()
    card = ScSelectedCard(m.rows)
    if card = invalid or card.scRef = invalid then return
    ep = card.scRef
    if ep.scAccess = "PAID"
        m.global.openFilm = ep
        return
    end if
    if ep.url = "" then return
    m.global.playItem = ScEpisodeItem(ep, ep.getParent(), ep.url)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.zone = "episodes"
        ' The row did not take it: Up goes to the seasons.
        if key = "up"
            toZone("seasons")
            return true
        end if
        return false
    end if
    ' The seasons.
    n = m.pills.count()
    if key = "down"
        toZone("episodes")
        return true
    end if
    if key = "OK"
        if m.state = "error"
            m.gen = m.gen + 1
            loadDetail()
        else if m.state = "ready"
            if m.rows.visible
                toZone("episodes")
            else
                ' A season whose episodes failed: ask again.
                m.seasonTimer.control = "stop"
                loadSeason()
            end if
        end if
        return true
    end if
    if m.state = "ready" and (key = "left" or key = "right")
        i = m.seasonIdx
        if key = "left" then i = i - 1 else i = i + 1
        if i < 0
            ' Left of the first pill: the capsule (the scene).
            return false
        end if
        if i > n - 1 then return true
        m.seasonIdx = i
        paintPills()
        ' The old season's row goes at once; the new one loads at rest.
        m.gen = m.gen + 1
        m.task = invalid
        ' A first page on its way is forgotten; a later page's request is
        ' dropped and asked again (nextPage) when that season shows again.
        gone = []
        for each k in m.cache
            c = m.cache[k]
            if c.loading
                if c.root.getChildCount() = 0 then gone.push(k) else c.loading = false
            end if
        end for
        for each k in gone
            m.cache.Delete(k)
        end for
        m.rows.content = invalid
        m.rows.visible = false
        c = m.cache[skey(m.seasons[i].season)]
        if c <> invalid and c.root.getChildCount() > 0
            drawEpisodes()
            nextPage()
        else
            showNote("Loading episodes" + Chr(8230))
            m.seasonTimer.control = "stop"
            m.seasonTimer.control = "start"
        end if
        return true
    end if
    return false
end function
