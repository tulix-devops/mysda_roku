# Review: 2026-12-10-movie-pass-hide (T83, Roku mySDAtv)

VERDICT: APPROVE

Reviewed: `git -C D:/Roku/mysdatv diff` on HEAD 24be774 (uncommitted).
- sha256 per file:
  - ScScene.brs 93f6325647b3f2ec37218993789fbe17b7671770ed813a78670167a7d3f6a72d
  - ScBuyPopup.brs fa811f7fab97b5130a99a0f7bae4322ccbf2f20b5c0e8339ef0a161b57bb83dd
  - ScDialog.brs 7d9168c7c4e4ea5fe6ff04c2d77a3dd8bc7de8b623422f8571fa234c9620e987
  - mysdatv-api-1-5-contract.md 50337cbf8570103349dcd2468fbdf8a7105fe55fda92542d591bf69ae49954e0
- 5 entries in the source listing: 4 modified files plus the untracked task folder.
- Pin unchanged: all four hashes and `git status --porcelain` matched review-1-pin.txt at the start and again before writing.

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| C1 | LOW | components/sc/tasks/ScFilmTask.brs:31 (used by ScScene.brs:591, 786); docs/team/knowledge/mysdatv-api-1-5-contract.md:150 | `listAll` stops at page 10 and still reports `ok: true`, so `m.listsRead` becomes true for a catalogue that was NOT read in full. Scenario: more than 500 films (10 x 50), the only priced title on page 11: `offersPass()` returns false and the pass card disappears, which breaks the rule "a list not fully read keeps the pass". The contract doc says Roku "reads every page of both lists before deciding", which is only true up to 10 pages. Not reachable today (live API: 2 films, 0 series). | Have `listAll` return `ok: false`, or a separate `complete: false`, when `pages > 10`, and feed `m.listsRead` from that. Or reword the doc line to "every page up to 10 (500 items); beyond that the lists count as read". |
| C2 | LOW | components/sc/widgets/ScBuyPopup.xml:14; components/sc/ScScene.brs:724-726 | Stale header comments: the popup is still described as always holding a "Movies pass" + "$10/month" card. Since T83 that card depends on `offersPass()`. | Add "(only while offersPass(); T83)" to both comments. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| (none) | | | | |

Security pass (Roku, so the checklist was translated item by item):
- Hardcoded secrets: none added. I grepped the diff and the task folder for token, secret, password, bearer, api key and authorization. The only hits are "(no token)" lines in fixture-server-log.txt, which record that no token was sent.
- Transport: no new endpoint in shipped code. tools/fixture-server.js serves plain http on 0.0.0.0:8787, but it is test-only, lives under docs/ (tools/deploy.ps1:18 excludes docs/ from the zip), and is the same pattern as the T26 original. Its only change is the `/fx/prices` switch (I checked this with `diff` against the T26 copy).
- Logging: no new print. The existing `onListDone` print logs only state and counts.
- Injection and dynamic URLs: none added. Card URLs still come from `res.buyUrl`/`res.passUrl`/`scBuy`, which ScFilmTask already validates (`buyUrl`, `ScMysdaUrlOk`, 160 chars).
- Dependencies: none.
- WebView, Android manifest, exported components, SharedPreferences storage, cleartext config: N/A (Roku).
- Platform claims: no commit, no `Platform-Ready:` trailer, `platforms.yaml` unchanged. N/A.

## Plan coverage
- Live API, pass-only PAID film: one "Buy on mySDAtv" card, no "Movies pass", buttons centred. **MET**. live-02 read at full size: one card "Buy on mySDAtv / Scan to buy", body "Already paid? Log in with that account. Or scan a code...". Button row centre about 637.5 against panel centre 638.5 (1280-wide capture).
- Fixture with prices: a pass-only film keeps the pass card, a priced film shows two cards, buttons centred. **MET**. fx-02 shows the "Movies pass $10/month" card. fx-03 shows "$4.99" plus the pass card, with the row centre about 639.5 against panel centre 640.
- Fixture with prices off: 403 popup without the pass. **MET**. fx-08 shows one "Buy on mySDAtv" card for the pass-only film, and the $19.99 series tag is also gone from the tab. That makes the fixture a true "no price tag anywhere" case.
- Every reachable ScDialog kind has centred buttons (exit, log in to watch recordings, film wait). **MET**. live-04 (2 buttons), live-03 (2 buttons) and fx-07 (1 button, Cancel) are centred to within about 1 px. fx-10 (OK) is centred too. I did not open fx-09.
- A free title and a paid title (after /fx/pay) still play. **MET**. media-player-free.xml shows state play at 13050 ms. media-player-paid.xml shows state play at 22700 ms. fixture-server-log shows the 403 and then a 200 for fixture-paid after /fx/pay.

## Notes
- **offersPass() vs the card price-tag rule:** it matches. ScFilmCard (source/ScData.brs:361) tags `scAccess = "PAID" and scPrice > 0`. ScSeriesPrice (ScData.brs:383-385) returns `ScPrice(scPrice)` only for PAID, and that is non-empty only for `scPrice > 0`. `offersPass` (ScScene.brs:779-787) tests the same thing on both lists. `priceOf` maps null, 0, strings and booleans to -1, so "price_cents null" is never a tag. Both toFilm and toSeries always add `scAccess` and `scPrice` (ScFilmTask.brs:78, 256), so there is no `invalid > 0` risk.
- **offersPass() vs the Flutter rule** (D:/Tulix/mysda 7e77c4e, `ScVod.offersPass`): the two are equivalent. Both keep the pass when any film or show is `paid && priceCents != null` (Flutter's priceCents is the >0 case), otherwise when either list is not `loaded`. The Flutter 401 wording variant ("Already paid? Log in with that account. Or $pay.") matches ScScene.brs:758 character for character. Flutter's `sells=false` variant has no Roku counterpart, and none is needed.
- **Every popup path goes through showBuy:** `m.buy.spec` is set only at ScScene.brs:767 (showBuy). The only caller is `onFilmPlayDone` (ScScene.brs:704), which all paths reach through `askFilm`: the tab, the series page, next episode (ScPlayer.brs:699/726 goes back through openFilm), Check payment (askFilm with check, a 401 re-shows through showBuy) and Log in (pendingFilm, then askFilm again). The pass decision is made fresh on every showBuy, including the re-show after a 401 during a check.
- **m.listsRead across loading, failure and retry:** it starts false (init), and `startFilms` runs only from `finishBoot` and from retry when `filmsState = "failed"`. In both cases `listsRead` is already false, so not resetting it in `startFilms` is safe. Partial failure (films ok, series failed, or a page failing mid-list) keeps it false. State is then "ok" when n > 0, so no retry runs and the pass stays for the session. That is the conservative side and matches Flutter. I confirmed the dev's decision 3 (a stale catFilms when a re-read returns 0 items): a re-read only follows `filmsState = "failed"`, which needs n = 0, so no earlier list was ever published. The only gap is the 10-page cap (C1). A deep link opened before the lists land (finishBoot calls `applyPendingDeepLink` right after `startFilms`) keeps the pass. The popup does not change when the lists land later, the same as Flutter.
- **Centring math:**
  - ScDialog: `rowW = x - 18` is the exact unlit row width, because the trailing gap is removed and labels always fall back to ["OK"]. `pad + Int((inner - rowW)/2)` centres the row in the 860 panel.
  - ScBuyPopup: `(inner - btnW) \ 2 \ 3 * 3` uses the same snapping as the cards line. It can sit up to 2 px left of the true centre, which matches the file's multiple-of-3 convention.
  - `ScPill.w` is an integer interface field set in `layout()`. The lit plate grows 4 px on both sides (ScPill.brs:paint, translation -g, width w+2g), so the centred row stays symmetric whichever pill is lit.
  - Everything else is untouched: y positions, panel size and the status row.
- **Missed dialogs:**
  - Every `openDialog` site goes to ScDialog: ScScene (exit, needLogin, needSub, accessError, filmWait, filmLocked, filmMissing, filmError) and ScAccount.brs:173/175 (help, signOut).
  - A grep for legacy Dialog, StandardMessageDialog, ProgressDialog and KeyboardDialog finds no other popup node.
  - The other ScPill users are on-screen rows, not popups: Account, Channel, Channels chips, Churches, Home, Movies, Radio, Series, and the SignIn submit on a full screen.
  - The ScPlayer panel is a recordings row with no pills.
  - Nothing was missed.
- **Scope:** the diff touches only the pass card condition, the 401 wording and the two button-row translations, plus doc and comment lines. No other user-facing "Movies pass" string exists (grep of components/ and source/ strings).
- **Contract doc:** accurate against the code. Card 3's condition "no pass_url (or no pass offered) AND card 1 not drawn" matches the `if pass and passUrl ... else if cards.count() = 0` branch. The only caveat is the "every page" wording in C1.
- **Not exercised on device** (I checked by reading the code instead): an episode popup, the lists-failed branch, and the Account Help and Log out dialogs. All of them use the same showBuy/ScDialog code shown above.
- Unrelated live-data observation: the live film titled "paid Movie Test" has slug `free-movie-test`, so its buy page reads ".../buy/films/free-movie-test" (live-02). That is backend data and existed before this task.
- The screenshots are ECP JPEGs, so the integrity tool does not check them. I read live-02, live-03, live-04, fx-02, fx-03, fx-07, fx-08 and fx-10 at full size. Each shows what the report cites it for.

Knowledge applied: roku-captures-are-jpeg-integrity-check-skips-them, spec-once-x-show-y-rules-can-erase-the-main-case, node-fields-read-back-as-double, a-cited-screenshot-must-show-the-finding-it-is-cited-for (summary), roku-media-player-query-proves-playback (summary), scope-the-channel-package-explicitly (summary), mysdatv-api-1-5-contract (app)
Knowledge contradicted: none
