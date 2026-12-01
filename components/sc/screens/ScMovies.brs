' ============================================================================
' ScMovies.brs - Movies & Series (T26 rework). One focus zone: the rows; with
' no rows and a failed load, the Try again pill.
' ============================================================================

sub init()
    ScEnsureGlobals()
    m.t = ScTheme()
    m.rows = m.top.findNode("rows")
    m.note = m.top.findNode("note")
    m.note.font = ScFont(m.t.fBold, 30)
    m.note.color = m.t.cText
    m.body = m.top.findNode("body")
    m.body.font = ScFont(m.t.fSemi, 24)
    m.body.color = m.t.cText2
    m.retry = m.top.findNode("retry")
    m.retryPill = m.retry.createChild("ScPill")
    m.retryPill.h = 64
    m.retryPill.fontSize = 24
    m.retryPill.text = "Try again"
    ScSetTitle(m.top.findNode("title"), m.top.findNode("subtitle"), "Movies & Series", "Films and series from mySDAtv")
    ScInitRowList(m.rows, 150)
    m.rows.observeField("rowItemSelected", "onCardSelected")
    m.top.observeField("focusedChild", "onFocusChild")
    ' The scene bumps filmsVersion once both lists have answered.
    m.global.observeField("filmsVersion", "onFilms")
    m.dirty = true
    ' A load failed once: Try again stays on the page (and keeps focus) while
    ' the lists are asked again.
    m.failedOnce = false
end sub

sub onActive()
    if not m.top.active then return
    ' A failed load is asked again whenever the page shows.
    if m.global.filmsState = "failed" then m.global.filmsRetry = m.global.filmsRetry + 1
    if m.dirty then rebuild()
end sub

sub onFilms()
    m.dirty = true
    if m.top.active then rebuild()
end sub

sub rebuild()
    m.dirty = false
    movies = []
    for each f in ScChildren(m.global.catFilms)
        movies.push(ScFilmCard(f))
    end for
    shows = []
    for each s in ScChildren(m.global.catSeries)
        shows.push(ScSeriesCard(s))
    end for
    ' A row with no cards is left out by ScApplyRows.
    ScApplyRows(m.rows, [
        { title: "Movies", items: movies, w: 340, h: 267, gap: 90 },
        { title: "Series", items: shows, w: 340, h: 267, gap: 90 }
    ])
    has = (m.rows.content <> invalid and m.rows.content.getChildCount() > 0 and m.rows.visible)
    state = m.global.filmsState
    if state = "failed" then m.failedOnce = true
    if state = "ok" or state = "empty" then m.failedOnce = false
    m.retry.visible = (not has and m.failedOnce)
    m.note.visible = not has
    m.body.visible = not has
    if not has
        if state = "failed"
            m.note.text = "Couldn't reach mySDAtv"
            m.body.text = "Check the connection, then choose Try again."
        else if state = "empty"
            m.note.text = "No movies or series yet"
            m.body.text = "Films and series from mySDAtv show here as soon as they're added."
        else if m.failedOnce
            m.note.text = "Trying again" + Chr(8230)
            m.body.text = ""
        else
            m.note.text = "Loading movies and series" + Chr(8230)
            m.body.text = ""
        end if
    end if
    ' Focus follows what is on the page while the viewer is on it.
    if m.top.isInFocusChain() then placeFocus()
    paintRetry()
end sub

sub placeFocus()
    if m.rows.visible and m.rows.content <> invalid and m.rows.content.getChildCount() > 0
        m.rows.setFocus(true)
    else if m.retry.visible
        m.retry.setFocus(true)
    end if
end sub

sub onFocusChild()
    if m.top.hasFocus() then placeFocus()
    paintRetry()
end sub

sub paintRetry()
    m.retryPill.lit = (m.retry.visible and m.retry.hasFocus())
end sub

sub onCardSelected()
    ScActivate(ScSelectedCard(m.rows))
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if key = "OK" and m.retry.visible and m.retry.hasFocus()
        if press and m.global.filmsState = "failed"
            m.global.filmsRetry = m.global.filmsRetry + 1
        end if
        return true
    end if
    return false
end function
