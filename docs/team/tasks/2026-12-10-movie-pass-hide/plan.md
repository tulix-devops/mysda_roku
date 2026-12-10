# T83 - Roku mySDAtv: no Movies pass while nothing has a price tag; centred dialog buttons

Owner (2026-12-10, via coordinator, pre-approved: branch production-latest, /solo):
1. "on Movie/Series tab If none of the movies or series have price tag We have to hide Movie Pass
   Widget, the widget which tells that Price is $10 a month" - match the Flutter TV rule
   (D:\Tulix\mysda tizen_webos_new 7e77c4e, T80 Q1 a).
2. "Buttons on Dialog Popups are not centered Horizontally Let's center them nothing else"
   (T80 dca0fef did it on LG/Samsung).

## Recon
- The Roku Movies & Series tab has no pass widget; the only "$10/month" is the "Movies pass"
  QR card in the buy popup (`ScScene.showBuy` -> `ScBuyPopup`), the one choke point for every
  popup path (tab, series page, next episode, Check payment 401, Log in).
- Lists: `m.global.catFilms` / `catSeries`, read in full (every page, up to 10) by ScFilmTask;
  `res.ok` only when every page answered.
- Live API 2026-12-10 (`api/films.json`, `api/series.json`): 2 films, both PAID with
  `price_cents` null; 0 series. So today no price tag anywhere.
- Dialog popups with buttons: `ScDialog` (exit, sign out, help, log in to watch, film
  wait/error/locked/missing, catch-up access) and `ScBuyPopup`. No legacy Roku Dialog nodes.
  Screen button rows (Account, Channel, Home, Radio, Series pills) are not dialogs: unchanged.

## Change
- `ScScene.brs`: `offersPass()` - true when a loaded film or series is PAID with scPrice > 0;
  else true while the lists are not read in full (`m.listsRead`, set when both lists answered
  ok); else false. `showBuy`: no pass card when false (a pass-only title falls to card 3
  "Buy on mySDAtv / Scan to buy / <its buy page>"); 401 body "Already paid? Log in with that
  account. Or ..." (no "Movies pass").
- `ScDialog.brs`, `ScBuyPopup.brs`: the button row centred in the panel (the buy popup
  snapped down to 3 px like its cards).
- App contract doc `docs/team/knowledge/mysdatv-api-1-5-contract.md`: the rule and the centred row.

## Acceptance (device)
- Live API: Movies tab, open a PAID pass-only film -> popup with one "Buy on mySDAtv" card,
  no "Movies pass" anywhere, buttons centred.
- Fixture with prices: a pass-only film still shows the "Movies pass $10/month" card; a priced
  film shows both cards; buttons centred.
- Fixture with prices off (`/fx/prices?off=1`): 403 popup without the pass.
- Every ScDialog kind reachable: exit, log in to watch recordings, film wait; buttons centred.
- A free title and a paid (paid via `/fx/pay`) title still play.

## Out of scope
Anything else; Flutter repo (read only); pushing; store.
