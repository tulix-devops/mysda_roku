# T83 report - Roku mySDAtv: no Movies pass while nothing has a price tag; centred dialog buttons

## STATUS
DONE on the device (Roku 192.168.0.106, dev sideload), live API and fixtures. Independent review: see
review-1.md. Nothing committed, nothing pushed.

## BRANCH
production-latest (owner pre-approved), HEAD 24be774, changes uncommitted.

## Summary
Owner 2026-12-10: (1) "If none of the movies or series have price tag We have to hide Movie Pass
Widget, the widget which tells that Price is $10 a month"; (2) "Buttons on Dialog Popups are not
centered Horizontally Let's center them nothing else". The Roku Movies & Series tab has no pass
widget; the only "$10/month" is the Movies pass QR card in the buy popup. Rule taken from the
Flutter TVs (D:\Tulix\mysda 7e77c4e, T80 Q1 a): no film or series with its own price -> no pass card
and no "Movies pass" words; a pass-only title then gets card 3 "Buy on mySDAtv / Scan to buy" (its
own buy page, which sells the pass too). Lists not read in full keep the pass.

## Files changed
- `components/sc/ScScene.brs`: `m.listsRead` (init false; set in `onListDone` to "both lists
  answered ok, every page"); new `offersPass()` (a film/series in `m.global.catFilms`/`catSeries`
  with scAccess PAID and scPrice > 0 -> true; else `not m.listsRead`); `showBuy` skips the pass card
  when false (falls to card 3) and the 401 body drops "or have the Movies pass".
- `components/sc/widgets/ScDialog.brs`: button row x = pad + Int((inner - rowW) / 2).
- `components/sc/widgets/ScBuyPopup.brs`: button row x = pad + (inner - rowW) \ 2 \ 3 * 3 (snapped
  like the cards); header comment.
- `docs/team/knowledge/mysdatv-api-1-5-contract.md`: "No price tag, no pass" rule, cards 2/3
  conditions, 401 body variant, centred button rows.
- Task folder: plan.md, this report, api/ (live list answers), tools/fixture-server.js (copy of the
  T26 paid-films fixture + `GET /fx/prices?off=1|0`), fixture-server-log.txt, media-player-*.xml,
  screenshots/.

## Decisions
1. "Price tag" = the card tag's data rule (ScFilmCard / ScSeriesPrice): PAID with price > 0.
   Episodes never carry their own price; an episode of a priced series counts through the series.
2. Roku reads every page (up to 10 x 50) before the lists land, so the Flutter paging caveat (T80
   decision 2) does not apply; a list that failed (`res.ok` false) keeps the pass (m.listsRead false).
3. `onListDone` keeps an old `catFilms`/`catSeries` when a re-read comes back with 0 items
   (pre-existing; re-reads only follow a failed load, so it cannot happen on today's path). Not changed.
4. Dialog popups = `ScDialog` (every `openDialog`: exit, log out, help, log in to watch, catch-up
   access, film wait/error/locked/missing) and `ScBuyPopup`. Grep: no legacy Roku Dialog nodes
   (`StandardMessageDialog|"Dialog"|ProgressDialog|KeyboardDialog` -> no hits). Screen button rows
   (Account, Channel, Home, Radio, Series pills, Movies retry) are not popups: unchanged.

## Verification
Device: Roku dev 192.168.0.106, sideloaded with tools/deploy.ps1 (live) and `-Fixtures
http://192.168.0.109:8787` (fixture build); live build re-installed at the end. Captures are JPEG
(ECP), so screenshot-integrity check.js does not cover them
([[roku-captures-are-jpeg-integrity-check-skips-them]]); each was read by eye.
- Live API (api/films.json: 2 films PAID, price_cents null; api/series.json: 0):
  - live-01: Movies tab, no price tags.
  - live-02: "paid Movie Test" (signed out, 401): ONE card "Buy on mySDAtv / Scan to buy /
    mysda.itulix.com/buy/films/free-movie-test"; body "Already paid? Log in with that account. Or
    scan a code ..."; no "Movies pass" anywhere; Log in | Not now centred.
  - live-03 log in to watch recordings (ScDialog, 2 buttons) centred; live-04 Leave mySDAtv? centred.
- Fixtures, prices on:
  - fx-01 tab with $4.99 / $19.99 tags; fx-02 pass-only film -> "Movies pass $10/month" card still
    there (403, Check payment | Not now centred); fx-03 priced film -> two cards, buttons centred.
  - fx-04 after /fx/pay?item=fixture-paid, Check payment -> plays (media-player state play,
    position 16.7 s -> 22.7 s; capture 0:24). fx-05 free film plays (state play, 13 s; capture 0:14).
- Fixtures, prices off (`/fx/prices?off=1`, relaunch):
  - fx-06 tab with no price tags; fx-07 "Opening Fixture Pass Only..." (1 button, centred; /fx/slow
    9 s); fx-08 same pass-only film, 403 -> ONE "Buy on mySDAtv" card, no pass; centred buttons.
  - fx-09 "We couldn't open it" (Try again | Not now, /fx/fail 500) centred; fx-10 "Paid videos
    can't play right now" (OK) centred.
- fixture-server-log.txt: the play calls behind fx-02/03/04/07/08/10.
- Not exercised on device: an episode popup (same `showBuy` path), the lists-failed branch of
  `offersPass` (read-through only), Account Log out / Help dialogs (same ScDialog code path).
- Compiler: none run (no bsc here); the device compiled and ran every path above.

## Reviews
review-1.md: APPROVE, no HIGH/MED, no security findings (pin matched).
| ID | Outcome |
|---|---|
| C1 LOW listAll caps at 10 pages yet reports ok | DOCUMENTED - contract doc line names the 10 x 50 cap; no logic change (owner scope; live has 2 films, 0 series) |
| C2 LOW header comments said the pass card is always there | FIXED - ScScene.brs showBuy header, ScBuyPopup.xml header |
The C1/C2 edits after the device run are comments and docs only (`git diff` of the .brs/.xml after
review-1-pin: comment lines only), so the device evidence stands.

## Rework 1 (owner 2026-12-10): player pause button over the seek bar
Owner: "take care of VideoPlayer Pause button which overlays the Seekbar slightly". The film and
recording player (ScPlayer vod mode) had the 92 px play/pause circle at y 890-982 and the -10/+10
circles at 898-990, over the track (896-904) and knob (887-913).
- `components/sc/ScPlayer.xml`: posText / durText y 880 -> 860; barTrack / barFill 896 -> 876;
  knob 887 -> 867.
- `components/sc/ScPlayer.brs`: knob y in the progress update 887 -> 867; controls centred on
  y 956 (was 936): play 910-1002, -10/+10 918-994, 17 px under the knob; bottom 1002 inside
  action-safe (1026). Title (744-828) and next-episode card (670-788) unchanged.
- Device (fixture build, Fixture Film One): r-02 playing, pause focused, clear of the bar;
  r-03 focus on -10, clear; media-player-rework.xml state play, 21.2 s. Live build re-installed.
- Review: trivial diff (coordinates only), security checklist walked by the dev: no input,
  network, storage, logging or dependency change. Recording (catch-up) mode uses the same nodes;
  not run (needs a subscribed account).

## Learnings candidates
- A paged loader with a page cap that reports ok on hitting the cap makes "fully read" rules
  quietly wrong; report a separate "complete" flag (review C1).
- A "hide X when nothing has Y" rule must keep X while the data that decides it is not fully read
  (Flutter T80 C1, applied here as m.listsRead).

## Blockers
None.

Knowledge applied: verify-on-device-not-in-the-compiler, roku-captures-are-jpeg-integrity-check-skips-them, node-free-deploy-and-capture-harness (summary), mysdatv-api-1-5-contract (app)
