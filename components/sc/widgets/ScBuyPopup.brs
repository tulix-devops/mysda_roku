' ============================================================================
' ScBuyPopup.brs - the buy popup (T26, API 1.6.0). Geometry, the TV
' reference (positions snapped down to multiples of 3 plane px, so codes land
' on whole pixels at 720p; measured on captures 23 and 32): panel 1350 x 672 with two cards,
' 860 x 672 with one (centred), 860 x 414 with none (no card band); side
' padding 57, top 57, bottom 39. Rows: title y 57 (52 high, XB 40), body
' y 121 (80, Semi 24), cards y 228 (600 x 222, 36 apart), buttons y 486
' (ScPill 72 high, 18 apart, centred: T83), status y 573 (60, Semi 22). The contract
' doc (mysdatv-api-1-5-contract, "Buy popup") carries the same numbers.
' ============================================================================

sub init()
    ScEnsureGlobals()
    m.t = ScTheme()
    m.top.findNode("dim").color = "0x07080CC8"
    m.shadow = m.top.findNode("shadow")
    m.panel = m.top.findNode("panel")
    m.panelGroup = m.top.findNode("panelGroup")
    m.titleLabel = m.top.findNode("title")
    m.bodyLabel = m.top.findNode("body")
    m.cardsGroup = m.top.findNode("cards")
    m.buttonsGroup = m.top.findNode("buttons")
    m.statusLabel = m.top.findNode("status")
    m.shadow.uri = ScShape("shadow14")
    m.shadow.blendColor = "0x000000C0"
    m.panel.uri = ScShape("r22")
    m.panel.blendColor = m.t.cSurface
    m.titleLabel.font = ScFont(m.t.fXB, 40)
    m.titleLabel.color = m.t.cText
    m.bodyLabel.font = ScFont(m.t.fSemi, 24)
    m.bodyLabel.color = m.t.cText2
    m.statusLabel.font = ScFont(m.t.fSemi, 22)
    m.statusLabel.color = m.t.cText1
    m.pills = []
    m.actions = []
    m.index = 0
end sub

sub onSpec()
    spec = m.top.spec
    if spec = invalid then return
    pad = 57
    cardW = 600
    gap = 36
    cards = spec.cards
    if type(cards) <> "roArray" then cards = []
    n = cards.count()
    if n > 2 then n = 2
    rowW = n * cardW
    if n = 2 then rowW = rowW + gap
    ' Never narrower than the dialog (860), so the body and the status line
    ' keep room with one card (device, pass only: the status was cut).
    w = rowW + 2 * pad
    if w < 860 then w = 860
    inner = w - 2 * pad

    m.titleLabel.translation = [pad, pad]
    m.titleLabel.width = inner
    m.titleLabel.text = bpStr(spec.title)
    m.bodyLabel.translation = [pad, pad + 52 + 12]
    m.bodyLabel.width = inner
    m.bodyLabel.text = bpStr(spec.body)

    ' The cards: built here once per popup; Check payment never touches them.
    ' With none, there is no card band (review-2 N1).
    cy = pad + 52 + 12 + 80 + 27
    band = 0
    if n > 0 then band = 222 + 36
    m.cardsGroup.removeChildrenIndex(m.cardsGroup.getChildCount(), 0)
    x = 0
    for i = 0 to n - 1
        c = cards[i]
        card = m.cardsGroup.createChild("ScQrCard")
        card.cardColor = m.t.cSurface2
        card.cardW = cardW
        card.kicker = bpStr(c.kicker)
        card.title = bpStr(c.title)
        card.body = bpStr(c.body)
        card.url = bpStr(c.url)
        card.translation = [x, 0]
        x = x + cardW + gap
    end for
    ' One card is centred.
    m.cardsGroup.translation = [pad + (inner - rowW) \ 2 \ 3 * 3, cy]

    m.buttonsGroup.removeChildrenIndex(m.buttonsGroup.getChildCount(), 0)
    m.pills = []
    labels = spec.buttons
    m.actions = spec.actions
    if type(labels) <> "roArray" or labels.count() = 0 then labels = ["Not now"]
    if type(m.actions) <> "roArray" then m.actions = []
    bx = 0
    for each text in labels
        p = m.buttonsGroup.createChild("ScPill")
        p.text = text
        p.translation = [bx, 0]
        bx = bx + p.w + 18
        m.pills.push(p)
    end for
    by = cy + band
    ' The row is centred in the panel, snapped like the cards (owner
    ' 2026-12-10, T83).
    btnW = bx - 18
    m.buttonsGroup.translation = [pad + (inner - btnW) \ 2 \ 3 * 3, by]
    ' The status line has its own row under the buttons, the panel's full
    ' width, kept even when empty: a check changes its words, never the
    ' panel's size.
    sy = by + 72 + 15
    m.statusLabel.translation = [pad, sy]
    m.statusLabel.width = inner
    h = sy + 60 + 39
    m.panel.width = w
    m.panel.height = h
    b = 36
    m.shadow.translation = [-b, -b + 24]
    m.shadow.width = w + 2 * b
    m.shadow.height = h + 2 * b
    m.panelGroup.translation = [(1920 - w) \ 2 \ 3 * 3, (1080 - h) \ 2 \ 3 * 3]
    m.index = 0
    m.top.status = ""
    onStatus()
    paint()
end sub

' Only the status line changes while a payment is checked.
sub onStatus()
    s = m.top.status
    t = ""
    if s = "checking"
        t = "Checking payment" + Chr(8230)
    else if s = "notPaid"
        t = "Not paid yet. Finish paying on your phone, then check again."
    else if s = "network"
        t = "Couldn't reach mySDAtv. Check the connection and try again."
    else if s = "error"
        ' The server answered, but not with a yes or a no (review-2 C3).
        t = "mySDAtv couldn't answer just now. Try again in a moment."
    end if
    m.statusLabel.text = t
end sub

function bpStr(v as dynamic) as string
    if v = invalid then return ""
    t = type(v)
    if t = "roString" or t = "String" then return v
    return ""
end function

sub paint()
    for i = 0 to m.pills.count() - 1
        m.pills[i].lit = (i = m.index)
    end for
end sub

sub answer(action as string)
    m.top.answer = { action: action }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return true
    if key = "left"
        if m.index > 0 then m.index = m.index - 1
        paint()
    else if key = "right"
        if m.index < m.pills.count() - 1 then m.index = m.index + 1
        paint()
    else if key = "OK"
        a = "close"
        if m.index < m.actions.count() then a = bpStr(m.actions[m.index])
        answer(a)
    else if key = "back"
        answer("close")
    end if
    ' Modal: nothing under it hears a key.
    return true
end function
