# Report — Roku: paid Movies & Series (mySDA API 1.6.0)

## STATUS
DONE on the device. Review-1 and review-2 REQUEST_CHANGES fixed (device re-checks); review-3 APPROVE, its doc findings applied.
Nothing committed, nothing pushed.

## BRANCH
Same as the API 1.5 task: the owner-approved `solo/2026-11-25-mysda-api-1-5`
is still NOT created (this session's permission check refused `git switch -c`
three times). The work sits uncommitted on `production-latest` (8563c56)
with T16's and the 1.5 task's files. Commit waits on the owner: create the
branch, or approve committing on `production-latest`.

## Summary
Owner (via Sylas, 2026-11-25): paid items carry a price; tapping one asks the
play endpoint; not bought → a popup with QR codes to the website's buy pages
and "Check payment" that asks again without rebuilding the screen; TV popup
"Buy + pass QR"; price tag only when there is a price, never "Free".

API checked first (spec 1.6.0 and live probes in `api/`): lists carry
`access`, `price_cents`, `buy_url`, `movies_pass`; `GET /api/films/{slug}/play
?format=json` answers 200 `{hls_url, expires_at}` / 401 / 403 (with
`buy_url`, `pass_url`, `pass_price_cents`) / 404 / 503. Live: `test-movie` is
PAID with no price (pass only), 401 without a token and with a bad one.

Built:
1. Prices: a PAID film sold alone shows "$4.99" as its tag (whole dollars
   "$10"); pass-only and FREE keep their length. A priced PAID series shows
   its price as the tag (seasons move to the line under the title) and on the
   Series page's counts line.
2. PAID episodes are listed (they were dropped for having no hls_url) and
   open through /play.
3. Every PAID item (and a FREE film with no usable playlist) asks /play with
   the viewer's token, whether or not the app thinks it is signed in:
   200 plays the signed address; 401 → popup with Log in; 403 → popup with
   Check payment; 503 → "Paid videos can't play right now"; 404 → "This isn't
   available"; no answer → Try again.
4. The popup (`ScBuyPopup`, the TV reference): title; one line of what to do;
   a "Buy this movie / Buy the series + price" card (only with a price) and a
   "Movies pass $10/month" card, each the Account QR card look with the code
   drawn on the device from the API's URL; buttons; a status row under them.
   Check payment changes only the status row; 200 closes it and plays.
5. A free episode ending with a PAID one next hands over to the same gate.
6. Mobile is not here (T27/T28 Flutter). The layout goes into the contract
   doc for the Flutter TVs and Apple TV.

## Files changed (this round)
- `components/sc/tasks/ScFilmTask.brs` — `toFilm` (price only when PAID,
  `scBuy`), `toSeries` (`scAccess`, `scPrice`, `scBuy`), `toEpisode` (PAID
  kept with url "", `scAccess`, `scBuy`, `scBuyPrice`, `scSeriesTitle`), new
  `priceOf`, `buyUrl`; `playFilm` rewritten for `?format=json`; `sessionEnded`
  removed (401 vs 403 now tells "log in" from "buy").
- `components/sc/tasks/ScFilmTask.xml` — interface notes.
- `source/ScData.brs` — `ScPrice` ("$10" for whole dollars, "" for ≤0),
  `ScFilmCard` (no "MOVIES PASS"), `ScSeriesCard` + new `ScSeriesPrice`,
  `ScFilmItem(film, url)` (no cookie), `ScEpisodeItem(ep, list, url)`, new
  `ScShortUrl`; `ScFilmBuyText` removed.
- `components/sc/ScScene.brs` — `onOpenFilm`, `askFilm(film, check)`,
  `onFilmPlayDone`, new `isEpisode`, `filmName`, `showBuy`, `hideBuy`,
  `onBuyAnswer`; `dropFilm` and `onOpenSignIn` close the popup;
  `restoreFocus` prefers the popup; `filmLogin` / `filmBuy` dialogs gone.
- `components/sc/ScScene.xml` — `<ScBuyPopup id="buy">` between the player
  host and the dialog.
- `components/sc/widgets/ScBuyPopup.xml`, `.brs` — new.
- `components/sc/widgets/ScQrCard.xml`, `.brs` — `url` (on-device code,
  `ScQrDraw`, 2 quiet modules in the 222 plate), `cardColor`.
- `components/sc/screens/ScSeries.brs` — PAID episode → `openFilm`; price on
  the counts line.
- `components/sc/ScPlayer.brs` — `findNext` keeps a PAID next episode;
  `playNext` hands it to the scene (closeOverlay, then openFilm).
- Task folder: `plan.md`, `api/` (spec + probes), `tools/fixture-server.js`
  (copied from the 1.5 task and extended: paid films, PAID series with FREE
  and PAID episodes, play endpoint, `/fx/viewer`, `/fx/pay`, `/fx/reset`),
  `bsc-run.txt`, `bsc-plant-run.txt`, `qr-decode.txt`, `media-player-*.xml`,
  `device-log-1.txt`, `fixture-server-log-1.txt`, `screenshots/00`–`22`.

## Decisions (owner away; routine, recorded)
1. The app never decides access: it asks /play for every PAID item, signed in
   or not. A 401 already carries the buy and pass links, so a signed-out
   viewer sees the codes at once (the old "Log in to watch" dialog is gone).
2. No token goes to the dev fixture server; it stands in for the viewer with
   its own state (`/fx/viewer`, `/fx/pay`). No password was typed anywhere.
3. A 401 for a stored mysda token clears it (spec: no token or it ran out;
   live: a bad token gets 401); an old wchupload session is kept for
   catch-up, as before.
4. TV "Buy button everywhere" = the popup wherever a paid item is opened
   (Movies row, Series page, next episode). No separate Buy pill on the
   Series page: its Check payment would need an episode to ask about.
   ASK OWNER if they want one.
5. Price format: "$4.99"; whole dollars without ".00" ("$10", "$10/month",
   as the owner wrote it).
6. Popup wording is ours, not the API's `error.message`, so every TV says
   the same words.
7. A signed playlist is never stored on the item (6-h grant; asked again on
   every open: knowledge/shared/lazy-single-use-playback-grants). Not
   handled: a grant running out mid-playback (films are far shorter).

## Verification
Static: brighterscript 0.73 — 0 errors, 59 files (`bsc-run.txt`); the plant
run catches 2 of 2 (`bsc-plant-run.txt`). `node tools/check-scope.js` —
"scope check: clean".

Device (Roku 192.168.0.106, LOCK roku held; fixture build, then the normal
build on the live API). Every capture opened and read; Roku captures are JPEG
(the screenshot-integrity tool checks PNG only). The video plane captures
black, so playback is proven by ECP `/query/media-player`.
- 01: Movies row "$4.99", pass-only "1H 30 MIN", "$2.99", Series
  "$19.99" with "· 2 seasons" in the line.
- 02: 403 popup, buy $4.99 + pass $10/month, Check payment | Not now.
- 03: Check payment unpaid → status "Not paid yet…", rest unchanged.
- 04 + `media-player-paid-film.xml` (state play): `/fx/pay`, Check payment → plays.
- 06: pass-only → one card (pass). 07: BUG — on the narrow panel the status
  was cut ("Not paid yet. Finis…"). FIXED: status gets its own row under the
  buttons (kept when empty, so a check never resizes the panel), panel ≥ 860,
  one card centred — 08, 09.
- 10: Not now → focus back on the card. 11: lock-off film → 503 dialog.
- 12: viewer out → 401 popup with Log in ("$10" buy card). 13: Log in → the
  app's sign-in screen (nothing typed). 14: Back → the card.
- 16: Series page "2 seasons · 65 episodes · $19.99". 17: paid S1 E2 →
  "Fixture Chronicles · S1 E2", "Buy the series $19.99" + pass.
- 18: hand-off — fixture log: `/fx/short.m3u8` at 18:37:25 (S1 E1, 20 s),
  `play fixture-chronicles-s1e2 → 403` at 18:37:45, popup up with no key
  pressed.
- 19 + `media-player-e2-paid.xml` (play, 10.7 s): series paid, Check payment
  → S1 E2 "Chapter 2" plays, Next card S1 E3.
- Live API (normal build): 20 — "Test Movie" shows "1 MIN", no price tag;
  21 — 401 popup with the pass card only and Log in; 22 +
  `media-player-live-free.xml` (play, 15.5 s of 60 s) — the free film plays.
- QR (`qr-decode.txt`): five codes from captures 02, 12, 17, 21 decode to the
  exact URLs (jsQR); a crop with no code decodes to nothing.

Not verified: a real signed-in account (200 or 403 from the live server);
a 503 from the live server; a grant running out mid-play; 720p devices.

Knowledge applied: dev-roku/async-gate-needs-generation-and-visible-state,
dev-roku/on-device-qr-encoder-in-brightscript,
dev-roku/verify-a-qr-from-a-device-capture-without-python,
shared/qr-payload-needs-link-grade-validation,
shared/lazy-single-use-playback-grants,
shared/close-overlay-layers-at-the-switch-not-per-caller,
dev-roku/shared-modal-must-not-restore-caller-focus (summary),
dev-roku/setfocus-on-ancestor-does-not-reclaim (summary).

## Learnings candidates
- A status line that shares a row with buttons gets the leftover width, which
  collapses when the panel narrows (one card): give it its own reserved row,
  so the words can change without the panel resizing.
- An access endpoint that answers 401 with the buy links lets a TV show the
  purchase codes to a signed-out viewer without a separate sign-in gate.
- Roku store: an in-app QR to a website purchase may clash with Roku's
  billing rules for selling digital content in a channel — check before
  certification (not verified here).

## Blockers
- Commit: the branch (above).
- Owner question: a Buy pill on the TV Series page (Decision 4).
- Risk to flag: Roku certification and external purchase QR codes.

## Review-1 fixes (review-1.md: REQUEST_CHANGES, no HIGH)
| ID | Sev | Status | Evidence |
|---|---|---|---|
| C1 | MED | FIXED — a 401 no longer clears the session in the task; with a mysda token sent (`hadToken`) the scene runs `startMe()` (`/account/me` clears only a session mysda refuses) | `ScFilmTask.brs` playFilm, `ScScene.brs` onFilmPlayDone; `grep ScClearAuth components/sc/tasks/ScFilmTask.brs` → none |
| C2 | MED | FIXED — contract doc: "Paid films and series (API 1.6.0)" and "Buy popup (must look the same on every TV)" sections; "(all FREE)" and "paid episodes dropped" removed | `docs/team/knowledge/mysdatv-api-1-5-contract.md` |
| C3 | LOW | FIXED — while checking, `error` (5xx, unusable 200) keeps the popup and shows the network status, like `network` | shot 25 (fixture `/fx/fail?code=500`: popup stays, "Couldn't reach mySDAtv…") |
| C4 | LOW | FIXED — no card drawn → body says "pay for it on mysda.itulix.com" instead of "scan a code" | `ScScene.brs` showBuy (not device-tested: needs both URLs invalid) |
| C5 | LOW | FIXED — the code is encoded 0.05 s after the card shows (encodeTimer) | shots 23/24: both codes drawn |
| S1 | LOW | FIXED — the Bearer goes only for a mysda-issued session (`ScAuthIsMysda`), never to the fixture server | `ScFilmTask.brs` playFilm |

Re-check on the device (LOCK roku; fixture build, then the normal build; fixture
server gained `/fx/slow` and `/fx/fail`; log `fixture-server-log-2.txt`; console in
`device-log-1.txt` — 0 BrightScript errors over both rounds):
- 23, 24: two-card popup in the shipped layout; "Not paid yet…" on its own row (review-1
  noted 02/03 showed the pre-fix layout).
- 25: Check payment under a 500 → popup stays, network status.
- 26: three quick presses of Check payment with a 5 s answer → "Checking payment…" and
  ONE play request (fixture log 18:54:18 held, 18:54:23 403); 27: "Not paid yet…" after.
- 28, 29: Cancel on "Opening…" with a 5 s answer → the late 403 (18:54:47) is dropped:
  the page with focus on the card, no popup.
- 30: Check payment answered 401 → the popup in its Log in form. 31: Back → the card.
- 32: live API, normal build: Test Movie → 401 popup, pass card only (unchanged).
Static after the fixes: brighterscript 0 errors, 59 files (`bsc-run-2.txt`); plant 2 of 2
(`bsc-plant-run-2.txt`); scope check clean.
Still unverified: a real signed-in account (live 200/403, and C1's `/account/me` path);
a deep link during the wait (code path reviewed in review-1, not exercised).

## Review-2 fixes (review-2.md: REQUEST_CHANGES on the doc; no HIGH, no security)
| ID | Sev | Status | Evidence |
|---|---|---|---|
| C2 geometry | MED | FIXED — the doc and the `ScBuyPopup.brs` header said 1348 x 690 (from my own header comment); code and captures: 1350 x 672 (two cards), 860 x 672 (one), 860 x 414 (none) | contract "Buy popup" rows table; reviewer measured 23 and 32 |
| C2 third card | MED | FIXED — "Buy on mySDAtv" / "Scan to buy" documented with when it appears | contract, Cards item 3 |
| C2 measurements | LOW | FIXED — every row's y / height / font / ink, card text positions, pill styling | contract "Buy popup" |
| C2 states | LOW | FIXED — Opening (Cancel), 404/503 during a check, 5xx outside the popup, dialog texts | contract "States around the popup" |
| C2 two lines | LOW | FIXED — Account section: the on-device encode is gone from the Account cards only; token goes only for a mysda session | contract lines in "Account QR cards" and "Paid films" |
| C3 wording | LOW | FIXED — a 5xx or refused 200 says "mySDAtv couldn't answer just now. Try again in a moment." in the popup (status "error") and in the dialog; no answer keeps the connection text | shots 33 (dialog, 500 on open), 34 (popup, 500 on Check payment); `fixture-server-log-3.txt` |
| N1 | LOW | FIXED — no card band with zero cards (`band = 0`) | code only: needs both URLs invalid, not drawn on the device |
Static: brighterscript 0 errors, 59 files (`bsc-run-3.txt`); plant 2 of 2 (`bsc-plant-run-3.txt`); scope clean.
Device (LOCK roku): fixture build for 33/34, then the normal build put back.

## Review-3 (review-3.md: APPROVE)
All seven review-2 findings FIXED (reviewer measured the panel and rows on shots 09, 21,
23, 24, 30, 32, 34). New, all applied as doc or comment edits (no code path changed):
| ID | Sev | Status |
|---|---|---|
| R3-3 | MED | DOC FIXED — QR module size given as the formula (6 px to version 4, 3 px from version 5: a film slug over 27 characters, a series slug over 26); `ScQrCard` comments corrected (version 4, 12 px of white). OWNER QUESTION: is a 3-px-module code (111-171 px) acceptable, or should long slugs get a larger code? |
| R3-1 | LOW | DOC FIXED — positions snap DOWN to multiples of 3 (860 panel at x 528, single card at 129); `ScBuyPopup.brs` header reworded |
| R3-2 | LOW | DOC FIXED — pill radius 35 at rest and focused (focused plate 80 high) |
| R3-4 | LOW | DOC FIXED — full /play status mapping (any 503 = lock-off; other unexpected = "couldn't answer"; no answer = 20 s timeout or connection error; "refused" = not a mysda /vod/ playlist) |
| R3-5 | LOW | DOC FIXED — shadow tint, vertical alignment, line gaps, no thousands separator |
| R3-6 | LOW | DOC FIXED — backing out of sign-in does not bring the popup back |
| R3-7 | LOW | FOLLOW-UP (outside this task) — Movies & Series and the Series page still say "Couldn't reach mySDAtv" on a server error |
Reviewer's notes answered: the two `/play -> 500` in one second before shot 33 are the
open (the fault was already on) and the scripted Try again; round 3 has no console log
(the 30-minute recorder had ended), so "0 BrightScript errors" covers rounds 1-2 only.

## Knowledge harvest (LOCK kb held through the commit)
Portfolio commit `d10070c` (agent-team main, ahead 5 of origin, NOT pushed; kb-lint
passed with warnings only, index rebuilt). New: shared/status-line-beside-buttons-needs-
its-own-reserved-row, shared/reference-doc-geometry-comes-from-code-formulas-or-captures,
shared/access-endpoint-401-with-buy-links-and-who-clears-the-session. Extended:
dev-roku/on-device-qr-encoder-in-brightscript (module formula), dev-roku/ninepatch-pill-
radius-off-by-one (bucketed radii), reviewer/a-cited-screenshot-must-show-the-finding-it-
is-cited-for (shot from before the fix), dev-roku/dev-only-fixture-build-and-short-vod-
for-auto-next (paid switches), dev-roku/roku-store-submission-checklist (UNVERIFIED open
question: external-purchase QR). App layer: the contract was written in-task; unchanged.
Portfolio report: `scan.js --repo mysdatv` does not reach D:\Roku ("no such directory
under D:\Tulix"); build ran; no delta line for this repo.
