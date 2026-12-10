' ============================================================================
' ScScene.brs - boot, the catalogue, the lazy schedules, the capsule, the
' screens, the dialog, sign-in and the catch-up gate, the one player, deep
' links and Back.
' ============================================================================

sub init()
    ? "[ScScene] init"
    ScEnsureGlobals()
    m.t = ScTheme()
    ScPaint(m.top, [["groundFill", "color", "cGround"], ["pageDim", "color", "cGround"], ["leftFade", "blendColor", "cScrim"], ["navFade", "blendColor", "cScrim"], ["logo", "uri", "logo"]])
    m.top.backgroundColor = m.t.cGround
    m.top.backgroundUri = ""

    m.screensGroup = m.top.findNode("screensGroup")
    m.nav = m.top.findNode("nav")
    m.dialog = m.top.findNode("dialog")
    m.signin = m.top.findNode("signin")
    ' The buy popup for a paid movie or episode (T26, API 1.6.0).
    m.buy = m.top.findNode("buy")
    m.buy.observeField("answer", "onBuyAnswer")
    m.playerHost = m.top.findNode("playerHost")
    m.channelPage = m.top.findNode("channelPage")
    m.seriesPage = m.top.findNode("seriesPage")
    m.logo = m.top.findNode("logo")
    m.clock = m.top.findNode("clock")
    m.navFade = m.top.findNode("navFade")
    m.pageDim = m.top.findNode("pageDim")
    m.leftFade = m.top.findNode("leftFade")
    m.clock.font = ScFont(m.t.fSemi, 27)
    m.clock.color = m.t.cText2

    m.screenNames = ["home", "channels", "radio", "catchup", "movies", "churches", "account"]
    m.current = "home"
    m.player = invalid
    m.pendingPlay = invalid
    m.authTask = invalid
    m.accessTask = invalid
    m.meTask = invalid
    m.waitMe = false
    m.booted = false
    m.pendingDeepLink = invalid

    m.global.schedStore = CreateObject("roSGNode", "ContentNode")
    m.schedTasks = {}
    m.schedQueue = []

    m.global.observeField("schedWant", "onSchedWant")
    m.global.observeField("openScreen", "onOpenScreen")
    m.global.observeField("openChannel", "onOpenChannel")
    m.global.observeField("openSeries", "onOpenSeries")
    m.global.observeField("playItem", "onPlayItem")
    m.global.observeField("closeOverlay", "onCloseOverlay")
    m.global.observeField("openDialog", "onOpenDialog")
    m.global.observeField("dialogResult", "onDialogResult")
    m.global.observeField("openSignIn", "onOpenSignIn")
    m.global.observeField("requestSignOut", "onRequestSignOut")
    m.global.observeField("checkAccess", "startAccessCheck")
    m.global.observeField("openFilm", "onOpenFilm")
    m.global.observeField("filmsRetry", "onFilmsRetry")
    m.listsPending = 0
    ' Both lists answered in full (every page) the last time they were read.
    m.listsRead = false
    m.filmGen = 0
    m.filmTask = invalid
    m.pendingFilm = invalid
    m.nav.observeField("choose", "onNavChoose")
    m.nav.observeField("navHasFocus", "onNavFocus")
    m.signin.observeField("outcome", "onSignInOutcome")
    m.signin.observeField("submitRequest", "onSignInSubmit")

    publishSession()
    initClock()
    startFeeds()
    showScreen("home", true)
end sub

' ----------------------------------------------------------------- boot --

sub startFeeds()
    m.feedTasks = []
    m.feedsPending = 0
    for each kind in ["tv", "lang", "radio"]
        task = CreateObject("roSGNode", "ScFeedTask")
        task.kind = kind
        task.observeField("done", "onFeedDone")
        m.feedTasks.push(task)
        m.feedsPending = m.feedsPending + 1
        task.control = "RUN"
    end for
    w = m.top.findNode("bootWatchdog")
    w.observeField("fire", "onBootWatchdog")
    w.control = "start"
end sub

sub onFeedDone(msg as object)
    task = msg.getRoSGNode()
    if task.kind = "tv" then m.global.catTv = task.result
    if task.kind = "lang" then m.global.catLang = task.result
    if task.kind = "radio" then m.global.catRadio = task.result
    m.global.catVersion = m.global.catVersion + 1
    m.feedsPending = m.feedsPending - 1
    ' Television is what Home opens on: the channel is ready when it lands.
    if task.kind = "tv" then finishBoot()
    if m.feedsPending <= 0
        m.feedTasks = []
        if not task.ok and m.global.catTv <> invalid and m.global.catTv.getChildCount() = 0
            ? "[ScScene] the catalogue did not load"
        end if
        finishBoot()
    end if
    applyPendingDeepLink()
end sub

sub onBootWatchdog()
    if not m.booted then ? "[ScScene] boot watchdog: entering with "; m.feedsPending; " feed(s) out"
    finishBoot()
end sub

sub finishBoot()
    if m.booted then return
    m.booted = true
    m.top.findNode("bootWatchdog").control = "stop"
    ' AppLaunchComplete marks the channel ready for input, once.
    m.top.signalBeacon("AppLaunchComplete")
    ' A stored session: learn now whether it has catch-up, so the live
    ' player can offer recordings from its first frame.
    if m.global.viewerSignedIn
        startAccessCheck()
        startMe()
    end if
    ' Films after the channel is up: never part of the boot gate
    ' (knowledge/dev-roku/secondary-feed-must-not-join-the-boot-gate).
    startFilms()
    startSite()
    ' The operators' channel order for the NEXT launch (review C2).
    m.orderTask = CreateObject("roSGNode", "ScFeedTask")
    m.orderTask.kind = "order"
    m.orderTask.control = "RUN"
    applyPendingDeepLink()
end sub

' ------------------------------------------------------------- schedules --

' One load per stream per 20 minutes, at most two at once. Never in the boot
' gate (knowledge/dev-roku/secondary-feed-must-not-join-the-boot-gate).
sub onSchedWant()
    stream = m.global.schedWant
    if stream = invalid or stream = "" then return
    if m.schedTasks.doesExist(stream) then return
    have = ScSched(stream)
    if have <> invalid and ScNowSecs() - have.scAt < 1200 then return
    for each q in m.schedQueue
        if q = stream then return
    end for
    m.schedQueue.push(stream)
    pumpSchedules()
end sub

sub pumpSchedules()
    while m.schedTasks.count() < 2 and m.schedQueue.count() > 0
        stream = m.schedQueue.shift()
        ch = ScChannelByStream(stream)
        if ch <> invalid and ch.scDvr <> ""
            task = CreateObject("roSGNode", "ScScheduleTask")
            task.stream = stream
            task.url = ch.scDvr
            task.observeField("done", "onSchedDone")
            m.schedTasks[stream] = task
            task.control = "RUN"
        end if
    end while
end sub

sub onSchedDone(msg as object)
    task = msg.getRoSGNode()
    stream = task.stream
    m.schedTasks.delete(stream)
    res = task.result
    if res <> invalid and res.scOk
        store = m.global.schedStore
        old = ScSched(stream)
        if old <> invalid then store.removeChild(old)
        store.appendChild(res)
        m.global.schedLast = stream
        m.global.schedVersion = m.global.schedVersion + 1
    end if
    pumpSchedules()
end sub

' --------------------------------------------------------------- screens --

function screenNode(name as string) as dynamic
    return m.top.findNode(name)
end function

' Show a capsule destination. focusContent: focus goes into the page (the
' viewer chose it); otherwise the capsule keeps focus.
sub showScreen(name as string, focusContent as boolean)
    if screenNode(name) = invalid then name = "home"
    hideOverlays()
    for each n in m.screenNames
        s = screenNode(n)
        s.visible = (n = name)
        s.active = (n = name)
    end for
    m.current = name
    m.nav.selected = name
    if focusContent
        m.nav.navHasFocus = false
        focusPage()
    end if
end sub

sub focusPage()
    ov = overlayUp()
    if ov <> invalid
        ov.setFocus(true)
    else
        screenNode(m.current).setFocus(true)
    end if
    ScFocusChanged()
end sub

sub onNavChoose()
    showScreen(m.nav.choose, true)
end sub

sub onNavFocus()
    open = m.nav.navHasFocus
    m.global.navOpen = open
    ' The page dims and the deep fade comes in WITH the capsule's own
    ' animation (same easing), from wherever they are now.
    anim = m.top.findNode("dimAnim")
    anim.control = "stop"
    pageTo = 0.0
    fadeTo = 0.0
    anim.duration = 0.18
    if open
        pageTo = 0.5
        fadeTo = 0.85
        anim.duration = 0.24
        m.navFade.visible = true
        m.pageDim.visible = true
    end if
    m.top.findNode("dimPage").keyValue = [m.pageDim.opacity, pageTo]
    m.top.findNode("dimFade").keyValue = [m.navFade.opacity, fadeTo]
    anim.control = "start"
    ScFocusChanged()
end sub

sub openNav()
    m.nav.navHasFocus = true
end sub

sub onOpenScreen()
    name = m.global.openScreen
    if name = invalid or name = "" then return
    m.pendingPlay = invalid
    dropFilm()
    destroyPlayer()
    closeDialog()
    showChrome(true)
    showScreen(name, true)
end sub

' The channel page sits over the current destination; the capsule still
' marks where the viewer came from (Home or Channels).
sub onOpenChannel()
    ch = m.global.openChannel
    if ch = invalid then return
    destroyPlayer()
    closeDialog()
    showChrome(true)
    hideOverlays()
    m.channelPage.channel = invalid
    m.channelPage.channel = ch
    m.channelPage.visible = true
    m.channelPage.active = true
    screenNode(m.current).visible = false
    m.nav.navHasFocus = false
    m.channelPage.setFocus(true)
    ScFocusChanged()
end sub

sub closeChannelPage()
    hideOverlays()
    screenNode(m.current).visible = true
    focusPage()
end sub

' The series page, like the channel page, over the current destination
' (Movies & Series); one overlay at a time.
sub onOpenSeries()
    s = m.global.openSeries
    if s = invalid then return
    destroyPlayer()
    closeDialog()
    showChrome(true)
    hideOverlays()
    m.seriesPage.series = invalid
    m.seriesPage.series = s
    m.seriesPage.visible = true
    m.seriesPage.active = true
    screenNode(m.current).visible = false
    m.nav.navHasFocus = false
    m.seriesPage.setFocus(true)
    ScFocusChanged()
end sub

' The overlay page on display (channel or series), or invalid.
function overlayUp() as dynamic
    if m.channelPage.visible then return m.channelPage
    if m.seriesPage.visible then return m.seriesPage
    return invalid
end function

sub hideOverlays()
    for each p in [m.channelPage, m.seriesPage]
        p.visible = false
        p.active = false
    end for
end sub

' The logo, the clock, the capsule and the fades: down only for the player
' and the sign-in page.
sub showChrome(on as boolean)
    m.nav.visible = on
    m.logo.visible = on
    m.clock.visible = on
    m.leftFade.visible = on
    m.screensGroup.visible = on
    if not on
        m.navFade.visible = false
        m.pageDim.visible = false
    end if
end sub

' ---------------------------------------------------------------- dialog --

sub onOpenDialog()
    spec = m.global.openDialog
    if spec = invalid then return
    m.dialogReturnNav = m.nav.navHasFocus
    m.dialog.spec = spec
    m.dialog.visible = true
    m.dialog.setFocus(true)
    ScFocusChanged()
end sub

sub closeDialog()
    if m.dialog.visible then m.dialog.visible = false
end sub

sub onDialogResult()
    r = m.global.dialogResult
    if r = invalid then return
    closeDialog()
    id = r.id
    idx = r.index
    if id = "exit"
        if idx = 0
            m.global.sdExitApp = true
            return
        end if
        openNav()
        return
    end if
    if id = "needLogin"
        if idx = 0
            onOpenSignIn()
            return
        end if
        m.pendingPlay = invalid
    else if id = "needSub"
        m.pendingPlay = invalid
        if idx = 0
            showChrome(true)
            showScreen("account", true)
            return
        end if
    else if id = "accessError"
        if idx = 0 and m.pendingPlay <> invalid
            ' The check runs in the background; focus goes back to the page
            ' rather than staying on the hidden dialog (review C2).
            startAccessCheck()
            restoreFocus()
            return
        end if
        m.pendingPlay = invalid
    else if id = "signOut"
        if idx = 0 then onRequestSignOut()
    else if id = "filmWait"
        ' Cancel: a late answer is stale.
        m.filmGen = m.filmGen + 1
        m.pendingFilm = invalid
    else if id = "filmError"
        if idx = 0 and m.pendingFilm <> invalid
            askFilm(m.pendingFilm, false)
            return
        end if
        m.pendingFilm = invalid
    end if
    restoreFocus()
end sub

sub restoreFocus()
    if m.buy.visible
        m.buy.setFocus(true)
    else if m.player <> invalid
        m.player.setFocus(true)
    else if m.signin.visible
        m.signin.setFocus(true)
    else if m.dialogReturnNav = true
        openNav()
    else
        focusPage()
    end if
    ScFocusChanged()
end sub

' --------------------------------------------------------------- session --

sub publishSession()
    auth = ScReadAuth()
    signedIn = (auth <> invalid)
    email = ""
    name = ""
    if signedIn
        if auth.customerEmail <> invalid then email = auth.customerEmail
        if auth.customerName <> invalid then name = auth.customerName
    end if
    if not signedIn then m.global.catchupAccess = ""
    m.global.viewerSignedIn = signedIn
    m.global.viewerEmail = email
    m.global.viewerName = name
    m.global.sessionVersion = m.global.sessionVersion + 1
end sub

sub onOpenSignIn()
    destroyPlayer()
    closeDialog()
    hideBuy()
    m.signinReturnNav = m.nav.navHasFocus
    showChrome(false)
    m.signin.visible = true
    m.signin.active = true
    m.signin.setFocus(true)
    ScFocusChanged()
end sub

sub onSignInSubmit()
    req = m.signin.submitRequest
    if type(req) <> "roAssociativeArray" or req.email = invalid then return
    if m.authTask <> invalid then return
    task = CreateObject("roSGNode", "ScAuthTask")
    task.kind = "signIn"
    task.email = req.email
    task.password = req.password
    ' The password is on the Task now; nowhere else.
    m.signin.submitRequest = {}
    task.observeField("result", "onAuthDone")
    m.authTask = task
    task.control = "RUN"
end sub

sub onRequestSignOut()
    if m.authTask <> invalid then return
    task = CreateObject("roSGNode", "ScAuthTask")
    task.kind = "signOut"
    task.observeField("result", "onAuthDone")
    m.authTask = task
    task.control = "RUN"
end sub

sub onAuthDone(msg as object)
    res = msg.getRoSGNode().result
    m.authTask = invalid
    if type(res) <> "roAssociativeArray" then return
    ? "[ScScene] auth "; res.kind; " ok="; res.ok; " reason="; res.reason; " status="; res.status
    m.global.catchupAccess = ""
    publishSession()
    if res.kind = "signIn" and m.signin.visible then m.signin.result = res
    if res.kind = "signIn" and res.ok = true then startAccessCheck()
end sub

sub onSignInOutcome()
    m.signin.active = false
    m.signin.visible = false
    showChrome(true)
    if m.signin.outcome = "signedIn" and m.pendingFilm <> invalid
        ' Logged in from the buy popup: ask /play again now (it plays if this
        ' account bought it, else the popup comes back with Check payment).
        focusPage()
        askFilm(m.pendingFilm, false)
        return
    end if
    m.pendingFilm = invalid
    if m.signin.outcome = "signedIn" and m.pendingPlay <> invalid
        ' The access check started on sign-in plays it when it answers.
        focusPage()
        return
    end if
    m.pendingPlay = invalid
    if m.signinReturnNav = true then openNav() else focusPage()
end sub

' ---------------------------------------------------------------- films --

sub startSite()
    task = CreateObject("roSGNode", "ScSiteTask")
    task.observeField("result", "onSiteDone")
    task.observeField("qrs", "onQrsDone")
    m.siteTask = task
    task.control = "RUN"
end sub

' The settings, then the Account QR cards (ScSiteTask). The task is kept
' (m.siteTask) until its run ends.
sub onSiteDone(msg as object)
    res = msg.getData()
    if type(res) <> "roAssociativeArray" then return
    ' The QR retry runs the settings call again: an empty answer never
    ' replaces good settings from before (review C4).
    cur = m.global.siteSettings
    if res.count() > 0 or type(cur) <> "roAssociativeArray" or cur.count() = 0 then m.global.siteSettings = res
end sub

' The Account QR cards. A call that did not answer 200 is tried once more,
' 30 s later (the whole site task: settings and cards).
sub onQrsDone(msg as object)
    q = msg.getData()
    if type(q) <> "roAssociativeArray" then return
    if q.status = 200 or type(m.global.accountQrs) <> "roAssociativeArray" or m.global.accountQrs.count() = 0 then m.global.accountQrs = q
    if q.status <> 200 and m.qrsRetry = invalid
        m.qrsRetry = CreateObject("roSGNode", "Timer")
        m.qrsRetry.duration = 30
        m.qrsRetry.repeat = false
        m.qrsRetry.observeField("fire", "startSite")
        m.qrsRetry.control = "start"
    end if
end sub

' Whatever a film request was waiting for is overtaken, and its popup goes
' (every caller moves focus on; knowledge/shared/close-overlay-layers-at-
' the-switch-not-per-caller).
sub dropFilm()
    m.filmGen = m.filmGen + 1
    m.pendingFilm = invalid
    hideBuy()
end sub

' The films and the series lists, one task each, for the Movies & Series
' destination (owner, 2026-11-25: its own tab, after Catch-up).
sub startFilms()
    if m.listsPending > 0 then return
    m.listsPending = 2
    m.listsFailed = false
    m.newFilms = invalid
    m.newSeries = invalid
    m.global.filmsState = "loading"
    m.global.filmsVersion = m.global.filmsVersion + 1
    m.filmsListTask = startList("list", "onListDone")
    m.seriesListTask = startList("series", "onListDone")
end sub

' Try again on Movies & Series, or the page shown after a failed load.
sub onFilmsRetry()
    if m.global.filmsState = "failed" then startFilms()
end sub

function startList(kind as string, handler as string) as object
    task = CreateObject("roSGNode", "ScFilmTask")
    task.kind = kind
    task.observeField("done", handler)
    task.control = "RUN"
    return task
end function

' Both answers in, the page is built once: a list landing while the viewer
' is on the other row never moves focus (review C9).
sub onListDone(msg as object)
    task = msg.getRoSGNode()
    res = task.result
    if type(res) <> "roAssociativeArray" or res.ok <> true then m.listsFailed = true
    if task.kind = "series" then m.newSeries = task.list else m.newFilms = task.list
    m.listsPending = m.listsPending - 1
    if m.listsPending > 0 then return
    m.filmsListTask = invalid
    m.seriesListTask = invalid
    m.listsRead = not m.listsFailed
    n = 0
    if m.newFilms <> invalid and m.newFilms.getChildCount() > 0
        m.global.catFilms = m.newFilms
        n = n + m.newFilms.getChildCount()
    end if
    if m.newSeries <> invalid and m.newSeries.getChildCount() > 0
        m.global.catSeries = m.newSeries
        n = n + m.newSeries.getChildCount()
    end if
    m.newFilms = invalid
    m.newSeries = invalid
    state = "empty"
    if n > 0
        state = "ok"
    else if m.listsFailed
        state = "failed"
    end if
    ? "[ScScene] movies & series: "; state; " ("; n; ")"
    m.global.filmsState = state
    m.global.filmsVersion = m.global.filmsVersion + 1
end sub

' A movie or an episode (openFilm). FREE with its own playlist plays at
' once. Anything else asks GET /api/films/{slug}/play first (API 1.6.0: the
' endpoint decides whether this viewer may watch, never the app), with a
' request generation and a visible "Opening" state
' (knowledge/dev-roku/async-gate-needs-generation-and-visible-state): a new
' item, a player, a deep link or Cancel makes a late answer stale.
sub onOpenFilm()
    film = m.global.openFilm
    if film = invalid then return
    m.filmGen = m.filmGen + 1
    m.pendingFilm = invalid
    hideBuy()
    if isEpisode(film)
        if film.scAccess <> "PAID" and film.url <> ""
            startPlayer(ScEpisodeItem(film, film.getParent(), film.url))
            return
        end if
    else if film.scAccess = "FREE" and film.scHls <> ""
        startPlayer(ScFilmItem(film, film.scHls))
        return
    end if
    askFilm(film, false)
end sub

function isEpisode(film as object) as boolean
    return film.hasField("scEpisode")
end function

' "Test Movie", or "Fixture Chronicles · S1 E2" for an episode.
function filmName(film as object) as string
    if isEpisode(film) and film.hasField("scSeriesTitle") and film.scSeriesTitle <> "" then return film.scSeriesTitle + " · " + film.scEpShort
    return film.title
end function

' check: Check payment on the popup - the popup stays as it is and only its
' status line says what is happening (owner: "won't rerender that screen").
sub askFilm(film as object, check as boolean)
    if check and m.buy.status = "checking" then return
    m.filmGen = m.filmGen + 1
    m.pendingFilm = film
    task = CreateObject("roSGNode", "ScFilmTask")
    task.kind = "play"
    task.film = film
    task.gen = m.filmGen
    task.observeField("done", "onFilmPlayDone")
    m.filmTask = task
    if check
        m.buy.status = "checking"
    else
        what = "this film"
        if isEpisode(film) then what = "this episode"
        m.global.openDialog = { id: "filmWait", title: "Opening " + filmName(film) + Chr(8230), body: "Checking that " + what + " is yours to watch.", buttons: ["Cancel"] }
    end if
    task.control = "RUN"
end sub

sub onFilmPlayDone(msg as object)
    task = msg.getRoSGNode()
    res = task.result
    if m.filmTask <> invalid and m.filmTask.isSameNode(task) then m.filmTask = invalid
    if type(res) <> "roAssociativeArray" or res.gen <> m.filmGen or m.pendingFilm = invalid then return
    film = m.pendingFilm
    checking = m.buy.visible
    ' A 401 with the stored token: /account/me says whether that session
    ' really ended (it clears and republishes only then; review-1 C1).
    if res.reason = "signIn" and res.hadToken = true then startMe()
    if res.ok = true
        m.pendingFilm = invalid
        hideBuy()
        if isEpisode(film)
            startPlayer(ScEpisodeItem(film, film.getParent(), res.url))
        else
            startPlayer(ScFilmItem(film, res.url))
        end if
        return
    end if
    if checking and res.reason = "buy"
        m.buy.status = "notPaid"
        return
    end if
    ' No answer, a server error or an unusable 200 while checking: the popup
    ' stays and says which (review-1 C3, review-2 C3); try again from there.
    if checking and (res.reason = "network" or res.reason = "error")
        m.buy.status = res.reason
        return
    end if
    if res.reason = "buy" or res.reason = "signIn"
        ' signIn while checking: the session ran out; the popup comes back
        ' with Log in instead of Check payment.
        closeDialog()
        showBuy(film, res)
        return
    end if
    hideBuy()
    closeDialog()
    if res.reason = "lockOff"
        m.pendingFilm = invalid
        m.global.openDialog = { id: "filmLocked", title: "Paid videos can't play right now", body: "mySDAtv can't play paid movies and episodes at the moment. Try again later.", buttons: ["OK"] }
    else if res.reason = "missing"
        m.pendingFilm = invalid
        m.global.openDialog = { id: "filmMissing", title: "This isn't available", body: "It may have been taken down. Try another one.", buttons: ["OK"] }
    else
        body = "This Roku couldn't reach mySDAtv. Check the connection and try again."
        if res.reason = "error" then body = "mySDAtv couldn't answer just now. Try again in a moment."
        m.global.openDialog = { id: "filmError", title: "We couldn't open it", body: body, buttons: ["Try again", "Not now"] }
    end if
end sub

' ----------------------------------------------------------- buy popup --

' "Buy + pass" (owner, 2026-11-25): a code for the item's own buy page when
' it is sold alone (it has a price), and one for the Movies pass while
' offersPass() (T83: none when no movie or series has a price tag). 403:
' Check payment; 401: Log in (with the same account the phone pays with).
sub showBuy(film as object, res as object)
    kicker = "Buy this movie"
    price = -1
    if isEpisode(film)
        kicker = "Buy the series"
        if film.hasField("scBuyPrice") then price = film.scBuyPrice
    else if film.scAccess = "PAID"
        price = film.scPrice
    end if
    buy = res.buyUrl
    if buy = "" and film.hasField("scBuy") then buy = film.scBuy
    ' No price tag on any movie or series: no Movies pass card and no pass in
    ' the words; a pass-only item then gets its own buy page, which sells the
    ' pass too (owner 2026-12-10, T83; the Flutter TVs' rule, T80).
    pass = offersPass()
    cards = []
    if price > 0 and buy <> "" then cards.push({ kicker: kicker, title: ScPrice(price), body: ScShortUrl(buy), url: buy })
    if pass and res.passUrl <> ""
        per = "Monthly"
        if res.passPrice > 0 then per = ScPrice(res.passPrice) + "/month"
        cards.push({ kicker: "Movies pass", title: per, body: "Every paid movie and series · " + ScShortUrl(res.passUrl), url: res.passUrl })
    else if cards.count() = 0 and buy <> ""
        ' No pass address in the answer (or no pass offered): the item's buy
        ' page sells the pass too.
        cards.push({ kicker: "Buy on mySDAtv", title: "Scan to buy", body: ScShortUrl(buy), url: buy })
    end if
    ' No usable link for a code: the words say where to pay instead
    ' (review-1 C4).
    how = "scan a code with your phone to pay on mysda.itulix.com"
    if cards.count() = 0 then how = "pay for it on mysda.itulix.com"
    if res.reason = "signIn"
        body = "Already paid? Log in with that account. Or " + how + "."
        if pass then body = "Already paid, or have the Movies pass? Log in with that account. Or " + how + "."
        buttons = ["Log in", "Not now"]
        actions = ["login", "close"]
    else
        body = UCase(Left(how, 1)) + Mid(how, 2) + ", then choose Check payment."
        buttons = ["Check payment", "Not now"]
        actions = ["check", "close"]
    end if
    m.buy.spec = { title: filmName(film), body: body, cards: cards, buttons: buttons, actions: actions }
    m.buy.visible = true
    m.buy.setFocus(true)
    ScFocusChanged()
end sub

' The buy popup may offer the Movies pass: a movie or series on Movies &
' Series is PAID with its own price (the card's price tag; episodes never
' carry one). With none, no pass (owner 2026-12-10: "If none of the movies or
' series have price tag We have to hide Movie Pass Widget"). Lists not read
' in full yet (loading, or a list failed) may hold a priced title: the pass
' stays, as before.
function offersPass() as boolean
    for each f in ScChildren(m.global.catFilms)
        if f.hasField("scAccess") and f.scAccess = "PAID" and f.scPrice > 0 then return true
    end for
    for each s in ScChildren(m.global.catSeries)
        if s.hasField("scAccess") and s.scAccess = "PAID" and s.scPrice > 0 then return true
    end for
    return not m.listsRead
end function

' Callers move focus on (a hidden node keeps focus otherwise).
sub hideBuy()
    if m.buy.visible then m.buy.visible = false
    m.buy.status = ""
end sub

sub onBuyAnswer()
    a = m.buy.answer
    if type(a) <> "roAssociativeArray" or not m.buy.visible then return
    act = a.action
    if act = "check"
        ' The same popup; only its status line changes until /play answers.
        if m.pendingFilm <> invalid then askFilm(m.pendingFilm, true)
        return
    end if
    if act = "login"
        ' pendingFilm stays: once signed in, /play is asked again.
        onOpenSignIn()
        return
    end if
    dropFilm()
    restoreFocus()
end sub

' GET /account/me: the name on Account, and a session the server ended.
' Its own Task, so it never waits behind a sign-in or the access check.
sub startMe()
    if m.meTask <> invalid then return
    task = CreateObject("roSGNode", "ScAuthTask")
    task.kind = "me"
    task.observeField("result", "onMeDone")
    m.meTask = task
    task.control = "RUN"
end sub

sub onMeDone(msg as object)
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
end sub

' --------------------------------------------------------- catch-up gate --

' Live and radio are free; a recording needs a signed-in viewer whose
' account has catch-up (check-purchase, productId 15). The client-side gate
' is the only one: getdvr.php itself is open (data-brief, reported).
sub startAccessCheck()
    if m.accessTask <> invalid then return
    task = CreateObject("roSGNode", "ScAuthTask")
    task.kind = "checkAccess"
    task.observeField("result", "onAccessDone")
    m.accessTask = task
    task.control = "RUN"
end sub

sub onAccessDone(msg as object)
    res = msg.getRoSGNode().result
    m.accessTask = invalid
    if type(res) <> "roAssociativeArray" then return
    access = res.access
    ? "[ScScene] catch-up access: "; access; " ("; res.status; ")"
    ' check-purchase refused the sign-in: it means no catch-up, nothing more;
    ' /account/me decides whether the session has ended (owner, 2026-11-27).
    if res.refused = true then startMe()
    if access = "unauthorized"
        m.global.catchupAccess = ""
        publishSession()
    else
        m.global.catchupAccess = access
        m.global.sessionVersion = m.global.sessionVersion + 1
    end if
    item = m.pendingPlay
    if item = invalid then return
    ' Refused: /me (asked above) decides between "log in again" and "not on
    ' this account"; onMeDone opens the dialog (review-4 M1).
    if res.refused = true and access = "no"
        m.waitMe = true
        return
    end if
    if access = "yes"
        m.pendingPlay = invalid
        startPlayer(item)
    else if access = "no"
        m.global.openDialog = { id: "needSub", title: "Catch-up isn't on this account yet", body: ScSubscribeText() + ScQrHint(" Or scan a code on the Account screen."), buttons: ["Account", "Not now"] }
    else if access = "unauthorized"
        m.global.openDialog = { id: "needLogin", title: "Please log in again", body: "Your session has ended. Log in to keep watching recordings.", buttons: ["Log in", "Not now"] }
    else
        m.global.openDialog = { id: "accessError", title: "We couldn't check your subscription", body: "Check the connection and try again.", buttons: ["Try again", "Cancel"] }
    end if
end sub

' ---------------------------------------------------------------- player --

sub onPlayItem()
    item = m.global.playItem
    if item = invalid then return
    if item.scKind = "catchup" and m.global.catchupAccess <> "yes"
        m.pendingPlay = item
        m.waitMe = false
        if not m.global.viewerSignedIn
            m.global.openDialog = { id: "needLogin", title: "Log in to watch recordings", body: "Catch-up keeps 21 days of every channel. Log in with your mySDAtv account.", buttons: ["Log in", "Not now"] }
        else
            startAccessCheck()
        end if
        return
    end if
    startPlayer(item)
end sub

sub startPlayer(item as object)
    ' Whatever was waiting on the catch-up check is overtaken: a late "yes"
    ' must not replace what is playing now (review C3). The same for a film.
    m.pendingPlay = invalid
    dropFilm()
    ' A player replacing a player (a recording opened from the live player,
    ' or Back from it to live) keeps the first one's way home.
    if m.player = invalid then m.playerReturnNav = m.nav.navHasFocus
    destroyPlayer()
    closeDialog()
    m.player = m.playerHost.createChild("ScPlayer")
    m.player.item = item
    showChrome(false)
    m.player.setFocus(true)
    ScFocusChanged()
end sub

sub destroyPlayer()
    if m.player = invalid then return
    ' Stop before removing: a Video node removed while playing keeps its
    ' decoder, and the next one cannot start.
    m.player.callFunc("teardown")
    m.playerHost.removeChild(m.player)
    m.player = invalid
end sub

' One layer at a time: the player closes onto the page it was opened from;
' the channel page closes onto its destination.
sub onCloseOverlay()
    if m.player <> invalid
        ' A recording opened from the live player goes back to that channel.
        item = m.player.item
        if item <> invalid and item.hasField("scBackTo") and item.scBackTo <> invalid
            live = ScLiveItem(item.scBackTo)
            if item.scProg <> invalid then live.scRec = item.scProg.scRec
            startPlayer(live)
            return
        end if
        destroyPlayer()
        showChrome(true)
        if m.playerReturnNav = true then openNav() else focusPage()
        return
    end if
    if overlayUp() <> invalid then closeChannelPage()
end sub

' ------------------------------------------------------------- deep link --

sub onDeepLink()
    m.pendingDeepLink = m.top.deepLink
    applyPendingDeepLink()
end sub

' contentId = a catalogue channel id plays it live; anything else lands on
' Home. A link can arrive while a player or a dialog is up (roInput, a
' certification path): bring the shell to a known state first
' (knowledge/dev-roku/deep-link-while-running-must-reset-the-shell).
sub applyPendingDeepLink()
    link = m.pendingDeepLink
    if link = invalid or not m.booted then return
    id = ScStr(link.id)
    ch = ScChannelById(id)
    if ch = invalid and m.feedsPending > 0 then return
    m.pendingDeepLink = invalid
    m.pendingPlay = invalid
    dropFilm()
    destroyPlayer()
    closeDialog()
    if m.signin.visible
        m.signin.active = false
        m.signin.visible = false
    end if
    showChrome(true)
    showScreen("home", true)
    if ch <> invalid
        ? "[ScScene] deep link -> "; ch.title
        m.global.playItem = ScLiveItem(ch)
    else
        ? "[ScScene] deep link id not in the catalogue: "; id
    end if
end sub

' ------------------------------------------------------------------ back --

' Back that nothing consumed: from the page it opens the capsule; from the
' capsule on any destination but Home it goes Home; from the capsule on Home
' it asks to leave. Left at a page's left edge opens the capsule too.
function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.player <> invalid or m.signin.visible or m.dialog.visible then return false
    if key = "back"
        if overlayUp() <> invalid and not m.nav.navHasFocus
            closeChannelPage()
            return true
        end if
        if not m.nav.navHasFocus
            openNav()
            return true
        end if
        ' A channel or series page under the capsule: Back returns to it.
        if overlayUp() <> invalid
            m.nav.navHasFocus = false
            focusPage()
            return true
        end if
        if m.current <> "home"
            showScreen("home", false)
            return true
        end if
        m.global.openDialog = { id: "exit", title: "Leave mySDAtv?", body: "", buttons: ["Exit", "Cancel"] }
        return true
    end if
    if key = "left" and not m.nav.navHasFocus
        openNav()
        return true
    end if
    return false
end function

' ----------------------------------------------------------------- clock --

sub initClock()
    t = m.top.findNode("clockTimer")
    t.observeField("fire", "onClockTick")
    t.control = "start"
    onClockTick()
end sub

sub onClockTick()
    m.clock.text = ScClock(ScNowSecs())
    m.global.minuteTick = m.global.minuteTick + 1
end sub
