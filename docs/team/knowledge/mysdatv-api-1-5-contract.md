---
topic: mysdatv-api-1-5-contract
summary: mySDA API 1.5.0/1.6.0 as built on Roku 2026-11-25 - church QR = page_url, Account QR cards (cross-TV layout), Movies and Series in their own tab after Catch-up, paid items via /play with the cross-TV buy popup, live player shows the playing channel's Catch-up to viewers with rights; the contract for Flutter/tvOS ports
platform: roku
applies-to: [mysdatv]
observed-in: [mysdatv]
date: 2026-11-25
source-task: mysdatv/docs/team/tasks/2026-11-25-mysda-api-1-5/ (paid: 2026-11-25-paid-films/)
---

# mySDA API 1.5.0 / 1.6.0: church QR, account QR cards, films and series, paid items (mysdatv)

## Fact

Spec: `https://mysda.itulix.com/api/public/openapi.json`. Measured 2026-11-25: films 0,
series 0, account-qrs 2, churches 237, all with `page_url`. **Movies and Series were
verified on the dev Roku with local fixtures only; nothing is proven against real
content.** This entry SUPERSEDES the QR and donate statements in
[[mysdatv-public-api-churches-contract]] and [[mysdatv-live-recordings-and-qr-contract]].

### Church QR
- Encodes `page_url` (whole value, `https://mysda.itulix.com/churches/<slug>`).
  `youtube_url` and `embed_url` are never read: YouTube is never played or embedded.
  The old "drop rows without a link" rule is gone. Hint: "Scan with your phone to open
  the church's page" (owner may reword). Decoded back from a device capture.

### Account QR cards (must look the same on every TV)
`GET /api/public/account-qrs` gives the cards; on Account AND Log in:
- One card per item, in API order, at most 3 (three are narrowed to 492 px).
- `label` as given (not upper-cased), small, above `title`, then `description`.
- The server PNG at `&size=198`, 1:1 in a 222 px white plate, on the LEFT; text on the
  right; cards side by side. Title 2 lines, description 3 lines.
- No cards when the API returns none or fails: no hard-coded fallback (it would differ
  from the other TVs). One retry after 30 s; an empty answer never replaces good data.
- Live labels today: "Scan to sign up", "Scan to give". Decoded: `.../register`, `.../donate`.
- Gone from the Account cards: the on-device QR encode path (they use the server PNG), the
  `/public/donate` lookup, the two fixed codes. (The buy popup below DOES draw its codes on
  the device, from the API's URLs.)

### Films and Series
- **Movies & Series is its own destination, right after Catch-up** (owner, 2026-11-25:
  "Movies and series Must be In separate tab"; an earlier build had them as rows on
  Catch-up, which the owner changed). Rows Movies, Series; a row with nothing is left
  out. With neither: "Loading movies and series…"; both answered empty -> "No movies or
  series yet" (today's live API); a call failed -> "Couldn't reach mySDAtv" + Try again,
  also asked again whenever the tab shows. Catch-up holds recordings only.
  A FREE film plays its `hls_url`; no sign-in. PAID: see below. T16's Home "Films" row
  was removed.
- Series -> seasons -> paged episodes: `/public/series/{slug}`, `/episodes?season=N`,
  50 per page. One pill per season; the rest of a season loads in the background
  (10 pages max). FREE episodes play `hls_url`; Next and end-of-episode play the next.
  A FREE episode without a playable mysda `/vod/` hls_url is dropped; a PAID one is
  listed and plays through `/play` (below). A PAID next episode goes through the same
  gate (plays if allowed, else the buy popup).
- States: loading, no episodes, 404 "isn't available any more", network error with
  Try again, later page failed ("50 of 62 episodes", quiet retry).

### Paid films and series (API 1.6.0, 2026-11-25)
Spec 1.6.0 and live probes: `mysdatv/docs/team/tasks/2026-11-25-paid-films/api/`. Live today:
`free-movie-test` FREE, `test-movie` PAID with `price_cents` null (pass only); Movies pass
$10/month; 0 series. **Verified on Roku with fixtures and with the live 401 only; no
signed-in account has been tried (no live 200 or 403 for a real token).**
- Items (films, series, episodes): `access` FREE|PAID; `price_cents` (US cents; null =
  free OR pass only); `hls_url` FREE only; `buy_url` PAID only (an episode's = its
  series' buy page). Lists also carry `movies_pass {price_cents, buy_url}`. A PAID series
  can hold FREE episodes: the episode's own `access` decides.
- **Price tag:** only for a PAID item with `price_cents` > 0: `$4.99`; whole dollars without
  ".00" (`$10`). Never a "Free" label; nothing for pass-only. Films: the tag replaces the
  length. Series: the tag is the price and "2 seasons" moves to the line under the title;
  the series page adds " · $19.99" to its counts line. Episodes: no tag change.
- **Opening a PAID item** (or a FREE film with no usable playlist): always
  `GET /api/films/{slug}/play?format=json` (episode slug for episodes), with
  `Authorization: Bearer <token>` only when the stored session is a mysda-issued one (an
  old wchupload session's token never goes to mysda; a dev fixture server never gets a
  token). Asked whether or not the viewer is signed in:
  - 200 `{hls_url, expires_at}` -> play it. A paid address is signed for 6 h: ask `/play`
    on every open, never store it on the item.
  - 401 SIGN_IN_REQUIRED / 403 PURCHASE_REQUIRED -> `{error{code,message}, buy_url,
    pass_url, pass_price_cents}` -> the buy popup (401: Log in; 403: Check payment).
  - 404 -> "This isn't available"; 503 VOD_LOCK_OFF -> "Paid videos can't play right now"
    ("mySDAtv can't play paid movies and episodes at the moment. Try again later.");
    no answer -> "We couldn't open it" + Try again.
  - A 401 sent WITH a token does not sign the viewer out by itself: ask `/account/me` and
    clear only what it refuses (Roku review-1 C1).
  - Never call `POST /api/films/{slug}/buy`, `/api/series/{slug}/buy`, `/api/films/pass`.
- QR payloads: only a whole `https://mysda.itulix.com/...` plain-path value, at most 160
  characters ([[qr-payload-needs-link-grade-validation]]).
- Phones (Flutter, not Roku): no QR; a Buy button that opens `buy_url` / `pass_url`.

### Buy popup (must look the same on every TV; Roku is the reference)
Roku `ScBuyPopup` (+ `ScQrCard`, `ScPill`) on a 1920x1080 plane. Positions are snapped
DOWN to a multiple of 3 px (so codes land on whole pixels at 720p): the 860 panel sits at
x 528 (not 530), y 204; the 1350 panel at x 285, y 204; a single card at x 129 in the panel
(not 130). Numbers below are the code's and were measured on device captures in
`2026-11-25-paid-films/screenshots/`: 23, 24, 30 (two cards), 09, 21, 32 (one card).
Fonts: Plus Jakarta Sans ExtraBold (XB) / Bold / SemiBold. Ink: primary `#FFFFFF`, caption
`#DADDE5`, secondary `#A6ABB8`.
- **Scrim and panel.** The page under it is dimmed by `#07080C` at alpha `0xC8` (~78 %).
  Panel fill `#12141B`, radius 22, a soft black shadow (extends 36 px round the panel, offset 24 px down), centred
  on the screen (snapped as above). The shadow is a blurred rounded-rect image tinted
  `#000000` at alpha `0xC0`. Padding: 57 left/right/top, 39 bottom.
  Size: **two cards 1350 x 672; one card 860 x 672** (the card centred in the panel);
  no card 860 x 414 (no card band).
- **Rows, from the panel's top** (y = top edge of the row):
  | y | row | height | style |
  |---|---|---|---|
  | 57 | title | 52 | XB 40, primary, one line, ellipsis, vertically centred |
  | 121 | body | 80 (2 lines reserved) | SemiBold 24, secondary, line gap 4, top |
  | 228 | cards | 222 | (absent with no card; the rows below move up 258) |
  | 486 | buttons | 72 | the row centred in the panel (snapped down to 3; T83, 2026-12-10), 18 apart |
  | 573 | status | 60 (2 lines, always reserved) | SemiBold 22, caption ink, line gap 2, top |
- **Title**: the movie's title, or "<Series> · S1 E2" for an episode.
- **Body** (our words, never the API's `error.message`):
  - 403: "Scan a code with your phone to pay on mysda.itulix.com, then choose Check payment."
  - 401: "Already paid, or have the Movies pass? Log in with that account. Or scan a code
    with your phone to pay on mysda.itulix.com." With no pass offered (see "No price tag,
    no pass" below): "Already paid? Log in with that account. Or scan a code ...".
  - no card could be drawn: "scan a code with your phone to pay on mysda.itulix.com"
    becomes "pay for it on mysda.itulix.com" (403: "Pay for it on mysda.itulix.com, then
    choose Check payment.").
- **Cards**: 600 x 222, 36 apart (two cards span 1236), the Account QR card look, card fill
  `#1B1E27`, radius 22. LEFT: a white 222 x 222 plate (radius 14) with the code drawn on
  the device from the URL (byte mode, level M, versions 1-10). Module size, as a formula:
  `n = modules + 4` (2 quiet modules a side), `unit = floor(222 / n)` snapped DOWN to a
  multiple of 3 (min 3), code centred in the plate (offset snapped down to 3). Results:
  version 3 (29 modules) and 4 (33) -> 6 px modules (174 / 198 px code); versions 5-10
  -> 3 px (111-171 px code). A film buy URL is version 4 up to a 27-character slug (a
  series 26); longer slugs halve the module size (an owner question: acceptable?).
  RIGHT, from x 246, width 330: kicker at y 20 (XB 19, secondary, one line, 28 high,
  vertically centred), title at y 52 (XB 26, primary, up to 2 lines, line gap 0), body
  at y 128 (SemiBold 20, secondary, up to 3 lines, line gap 2).
  Which cards, in this order (at most two):
  1. Only when the item has a price (`price_cents` > 0; an episode: its series' price)
     and a buy URL (`buy_url` from the 401/403, else the item's own): kicker "Buy this
     movie" / "Buy the series", title the price ("$4.99", "$10"; no thousands separator:
     "$1234.50"), body the URL without
     "https://" ("mysda.itulix.com/buy/films/<slug>").
  2. When `pass_url` is valid AND the pass is offered: kicker "Movies pass", title "$10/month" (from
     `pass_price_cents`; "Monthly" when absent), body "Every paid movie and series ·
     mysda.itulix.com/buy/pass".
  3. Only when there is no `pass_url` (or no pass is offered) AND card 1 was not drawn, but a buy URL exists:
     kicker "Buy on mySDAtv", title "Scan to buy", body the short URL (the item's buy page
     sells the pass too).
  A pass-only item (price null) therefore shows ONE card: the pass, or card 3 when no pass
  is offered.
  **No price tag, no pass** (owner 2026-12-10, T80 Flutter TVs, T83 Roku): the pass is
  offered only while a loaded movie or series is PAID with its own `price_cents` > 0 (the
  card's price tag; episodes never carry one), or while the lists are not read in full
  (loading, or a list failed: it may hold a priced title). Roku: `offersPass()` in
  `ScScene.brs`; it reads every page of both lists before deciding, up to the loader's cap
  of 10 pages x 50 (a priced title past item 500 would not count; T83 review C1). Only
  `https://mysda.itulix.com/<plain path>` values of at most 160 characters become codes.
- **Buttons** (pills: Bold 26, 72 high, side padding 34 each side of the text, corner
  radius 35 at rest and focused (the focused plate is 80 high, so not fully round); at rest
  white at 14 % with white ink; focused: white fill, `#07080C` ink, grown 4 px all round,
  soft shadow): 403 "Check payment" | "Not now"; 401 "Log in" | "Not now".
  The first is focused on open; Left/Right move; OK answers; Back = Not now. The popup is
  modal: every key stops there.
- **Status row**, full inner width, kept even when empty so a check never resizes the
  panel. Texts:
  - "" (on open)
  - "Checking payment…" (while `/play` is asked again)
  - "Not paid yet. Finish paying on your phone, then check again." (403)
  - "Couldn't reach mySDAtv. Check the connection and try again." (no answer: a 20 s
    timeout or a connection error)
  - "mySDAtv couldn't answer just now. Try again in a moment." (any other unexpected
    status, or a 200 whose `hls_url` is not a mysda `/vod/` playlist)
  Status mapping of `/play`: 200 + valid `/vod/` hls_url -> play; 401 -> Log in form;
  403 -> Check payment form / "Not paid yet"; 404 -> not available; ANY 503 -> lock-off
  (whatever its error code); everything else -> the "couldn't answer" text.
- **Check payment:** ask `/play` again; nothing on the popup changes but the status row.
  200 -> close and play; 403 -> "Not paid yet…"; no answer / 5xx -> the two texts above;
  401 -> the popup is rebuilt in its Log in form (status cleared); 404 -> the popup closes
  and "This isn't available" shows; 503 -> the popup closes and "Paid videos can't play
  right now" shows. A press while a check is running is ignored.
- **Log in:** the app's sign-in screen; once signed in, `/play` is asked again (plays, or
  the popup in its 403 form). Backing out of sign-in does NOT bring the popup back: the
  item is dropped and focus returns to the page. Not now / Back: close, focus back on the
  item.

States around the popup (Roku's standard dialog: panel 860 wide, XB 40 title, SemiBold 24
body, pills, the button row centred in the panel - T83 2026-12-10):
- While `/play` answers on open: "Opening <title>…" / "Checking that this film (this
  episode) is yours to watch." [Cancel]. Cancel or Back drops the answer when it comes.
- 404: "This isn't available" / "It may have been taken down. Try another one." [OK]
- 503: "Paid videos can't play right now" / "mySDAtv can't play paid movies and episodes
  at the moment. Try again later." [OK]
- No answer: "We couldn't open it" / "This Roku couldn't reach mySDAtv. Check the
  connection and try again." [Try again | Not now]; a 5xx or a refused 200 has the body
  "mySDAtv couldn't answer just now. Try again in a moment."

### Live player: Catch-up rights show that channel's Catch-up (every TV; Roku is the reference)
Owner, 2026-11-26: "if User has Rights to Catchup, VideoPlayer must show corresponding
Catchup not another LiveChannels when Landscape on TV version", and on the reachable
live-channels row Roku kept behind Down: "Remove it" (2026-11-26). Built on Roku
2026-11-19 (captures in `2026-11-19-live-dvr-login-qr/screenshots/`: 10 playing, 11 back
to live, 18 back highlights the one watched); the live-channels row and tab line were
removed for viewers with rights on 2026-11-26 (captures in
`2026-11-26-live-catchup-only/screenshots/`).
- **Who has Catch-up rights:** signed in AND `POST /api/account/check-purchase`
  `{"productId":15,"collectionId":null}` answered 2xx (a 2xx that says `data:false` is a
  no). 401/403: no rights, whatever the message ("Unauthenticated." included); it NEVER
  ends the session (owner, 2026-11-27: "Only /account/me"). On a sign-in refusal the app
  asks `GET /api/account/me`, the only call that may end a session (as for `/play`).
  If the viewer had tapped a recording, the answer waits for /me: session ended -> "Please
  log in again"; /me fine -> "Catch-up isn't on this account yet"; /me can't judge it (a
  sign-in from the old wchupload system, which /me never checks, or no answer) -> "Log in
  again to watch recordings", nothing cleared.
  It is asked at start-up for a stored session and again by the live player when the
  answer is unknown or failed. It never opens a dialog in the live player:
  unknown, failed, signed out or "no" all look like "no rights".
- **Whose Catch-up:** the channel playing in the full-screen player, not another one: its
  aired programmes that have their own recording, newest first, at most 48 (about two
  days of an hourly channel; the Catch-up screen keeps the full range). Switching channel
  from the live row (only shown to a rights holder while that channel has no recordings,
  or under the late rule below) loads the new channel's recordings; that OK counts as the
  viewer's hand on the row, so the live row stays until the panel next hides.
- **With rights** (and that channel has recordings): the panel at the bottom is that
  channel's **recordings ONLY**. No live-channels row, no tab line, nothing on Up/Down;
  to watch another channel the viewer goes Back to the app and picks it there.
  OK on a recording plays it in the catch-up player (seek, pause, Next = the next newer
  recording). Back, or the end of the last recording, returns to THAT channel live with
  the FIRST recording opened from the row highlighted, even after Next has played newer
  ones (owner, 2026-11-26: "The first one opened, as Roku's code does"); a second Back
  leaves the player.
- **Without rights**, or the channel has no recordings yet: today's live channels row,
  no dialog.
- **The panel** (the title, clock, hint and row over the video) hides 5 s after the last
  key and never while an error shows; the first key on a hidden panel only brings it back.
- **A late answer:** rights or the channel's recordings arriving while the panel is up
  and the viewer has pressed a key do not swap the row under their hand (they keep the
  live row they are using); the swap to recordings happens when the panel next hides, so
  the next time it shows it is the recordings. An answer that arrives while the panel is
  hidden applies at once (nobody is using the row then).
- **Layout on Roku** (1920x1080; positions in px, every number from `ScPlayer.brs` /
  `ScPlayer.xml`): hint line at x 96, y 700 (Bold 22, secondary): "Left / Right to
  choose · OK to watch this recording" on the recordings row (the live row keeps "Left /
  Right to switch · OK for the channel page"). Cards bottom-aligned at y 930, 22 apart, up to 6 shown:
  the highlighted one 336 x 189 with a soft white glow (no border), the rest 240 x 135
  dimmed to 72 %; radius 14; the programme's grab, or the channel logo on a white plate
  when the grab is the placeholder. Under each: the programme title (Bold 23 highlighted
  / 20) and when it aired, "Today · 8:30 PM" (SemiBold 20 / 19). 6 cards is a Roku
  sizing choice; the rules above are the contract.
- **Phones:** the same rule in landscape (other workers own those builds).
- Not verified with a real subscribed account on Roku: the 2026-11-19 and 2026-11-26
  captures used a debug override of the access answer. A real account's check-purchase answer is still
  wanted (open question S1 in [[mysdatv-live-recordings-and-qr-contract]]).

## Why it matters

Flutter (T27-T29) and Apple TV must match the Roku cards and the buy popup exactly; the
older entries still describe hard-coded links and would send a port the wrong way.

## How to apply

Follow the layouts above for the cards and the buy popup; read `page_url` for churches;
let `/play` decide access for every PAID item; re-measure films and series once the
backend has content, and try a real signed-in account against `/play` before relying on
its 401 meaning "session ended".

## Related

[[mysdatv-public-api-churches-contract]], [[mysdatv-live-recordings-and-qr-contract]], [[list-lookahead-recheck-on-page-land-and-last-page-stop]], [[dev-only-fixture-build-and-short-vod-for-auto-next]]
