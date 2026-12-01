' ============================================================================
' ScQrCard.brs - one Account QR card: the server's picture of the code, and
' the API's words beside it.
' ============================================================================

sub init()
    m.t = ScTheme()
    card = m.top.findNode("card")
    card.uri = ScShape("r22")
    card.blendColor = m.top.cardColor
    plate = m.top.findNode("qrPlate")
    plate.uri = ScShape("r14")
    plate.blendColor = m.t.cPlate
    k = m.top.findNode("kickerLabel")
    k.font = ScFont(m.t.fXB, 19)
    k.color = m.t.cText2
    t = m.top.findNode("titleLabel")
    t.font = ScFont(m.t.fXB, 26)
    t.color = m.t.cText
    b = m.top.findNode("bodyLabel")
    b.font = ScFont(m.t.fSemi, 20)
    b.color = m.t.cText2
    m.pngObserved = false
    m.encodeTimer = m.top.findNode("encodeTimer")
    m.encodeTimer.observeField("fire", "encodeUrl")
end sub

' The words take what the card's width leaves right of the plate.
sub onWidth()
    w = m.top.cardW
    if w < 420 then w = 420
    m.top.findNode("card").width = w
    for each id in ["kickerLabel", "titleLabel", "bodyLabel"]
        m.top.findNode(id).width = w - 246 - 24
    end for
end sub

' The server's picture: shown once it has loaded, so a failed or slow one
' leaves the white plate, never a broken image.
sub onPng()
    p = m.top.findNode("qrPng")
    p.visible = false
    if not m.pngObserved
        p.observeField("loadStatus", "onPngStatus")
        m.pngObserved = true
    end if
    p.uri = m.top.png
end sub

sub onCardColor()
    m.top.findNode("card").blendColor = m.top.cardColor
end sub

' A link drawn as a code on the device, in the plate (222 px: a buy page of
' about 45 bytes is version 4: 6-px modules with 12 px of white round them;
' version 5+ (a slug over 27 characters) drops to 3-px modules, the
' 3-px grid; review-3 R3-3).
' The plate shows at once; the code follows a frame later, so the panel
' around it paints first (review-1 C5).
sub onUrl()
    m.encodeTimer.control = "stop"
    g = m.top.findNode("qrCode")
    g.removeChildrenIndex(g.getChildCount(), 0)
    if m.top.url <> "" then m.encodeTimer.control = "start"
end sub

sub encodeUrl()
    if m.top.url = "" then return
    if not ScQrDraw(m.top.findNode("qrCode"), m.top.url, 222, 2) then ? "[ScQrCard] too long for a code: "; Len(m.top.url)
end sub

sub onPngStatus()
    p = m.top.findNode("qrPng")
    p.visible = (p.loadStatus = "ready" and p.uri <> "")
    if p.loadStatus = "failed" then ? "[ScQrCard] picture failed: "; p.uri
end sub

sub onText()
    ' The API's label as given, not upper-cased: the card must read the same
    ' on every mySDAtv TV (owner, 2026-11-25).
    m.top.findNode("kickerLabel").text = m.top.kicker
    m.top.findNode("titleLabel").text = m.top.title
    m.top.findNode("bodyLabel").text = m.top.body
end sub
