' ============================================================================
' ScLinks.brs - the Account QR cards, side by side, below the content on Log
' in and on Account (owner, 2026-11-19: "below, horizontally"; owner,
' 2026-11-25: the cards come from GET /api/public/account-qrs, TV only, the
' SAME on every TV platform). One place for the row, so the two screens never
' drift apart.
'
' The cross-TV layout (spec relayed 2026-11-25): one card per item, in the
' API's order; `label` small above `title`, then `description`, beside the
' QR picture from `qr_png_url`; picture on the left, text on the right;
' cards side by side. They replace the two hard-coded codes (sign-up,
' donate) T16 drew on the device.
' ============================================================================

' Fills a Group (placed at the row's top-left) with one ScQrCard per card in
' m.global.accountQrs. 600-px cards 36 apart; three are narrowed to fit the
' row's 1548 px. No cards (none set up, API not answered) = an empty row.
' Rebuilt only when the list changed (the cards then keep their pictures).
sub ScAccountQrsDraw(row as object)
    items = []
    q = m.global.accountQrs
    if type(q) = "roAssociativeArray" and type(q.items) = "roArray" then items = q.items
    sig = ""
    for each it in items
        sig = sig + it.png + "|" + it.label + "|" + it.title + "|" + it.body + Chr(10)
    end for
    if row.hasField("scQrSig") and row.scQrSig = sig then return
    if not row.hasField("scQrSig") then row.addFields({ scQrSig: "" })
    row.scQrSig = sig
    row.removeChildrenIndex(row.getChildCount(), 0)
    n = items.count()
    if n = 0 then return
    gap = 36
    w = 600
    if n > 2 then w = (1548 - gap * (n - 1)) \ n \ 3 * 3
    x = 0
    for each it in items
        c = row.createChild("ScQrCard")
        c.cardW = w
        c.kicker = it.label
        c.title = it.title
        c.body = it.body
        c.png = it.png
        c.translation = [x, 0]
        x = x + w + gap
    end for
end sub
