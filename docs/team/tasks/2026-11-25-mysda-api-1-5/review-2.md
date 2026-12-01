# Review: 2026-11-25-mysda-api-1-5 (T26), re-review of the fix round

VERDICT: APPROVE

Reviewed: the uncommitted working tree on `production-latest` at HEAD 8563c56 (`git diff` sha256 3041a4a213df2cc678db5edf54b7b1f79a16dd19f704214f5a0fd47facfc5fe7, plus untracked files), checked against `review-2-pin.txt` (89 files hashed; 38 lines in `git status --porcelain`). Pin: unchanged for every source file, checked at the start and again before writing. One evidence log changed after dispatch: `fixture-server-log-2.txt` (see Notes).

Changed since review.md (comparing the hashes in the two pins):
- Code and config: ScPlayer.brs, ScScene.brs, ScAccount.brs, ScSeries.brs/.xml, ScFilmTask.brs/.xml, ScQrCard.brs/.xml, ScData.brs, ScNet.brs, tools/deploy.ps1, platforms.yaml.
- Task folder: report-roku.md, fixture-server.js, plus the new device evidence (screenshots 00-23, device-log-1.txt, fixture-server-log-2.txt, media-player-*.xml, qr-decode.txt).

## Earlier findings (re-review only)
| ID | Status | Evidence |
|----|--------|----------|
| C1 MED pills do not scroll | FIXED | `paintPills` (ScSeries.brs:322-328) slides the group so the chosen pill's right edge stays at x 1736 or less. The left edge then equals 1736 minus the pill width, so the pill is always fully on screen. Moving back left clears the shift. Shot 21 (14 seasons): Season 14 is lit inside the safe area and earlier pills slide under the capsule, as cards do (shot 18). Server log: only `season=14` was requested after 13 fast Rights (the seasonTimer waits for rest). |
| C2 LOW back-to-back stops at the page end | FIXED (design changed) | The focus lookahead is gone (grep `lookahead`/`onCardFocused`: comments only). `nextPage()` (236-243) chains the season's pages as each one lands, last-page stop first, 10 pages at most. ScPlayer `onEnded` (237) reads `findNext()` again, so episodes appended while one played are found. `fixture-server-log-2.txt`: season 2 page 2 at 22:37:15, one second after page 1, with no scrolling. The end-of-loaded-list case in the player is proven in code only (see N4). |
| C3 LOW silent later-page failure | FIXED | Row title "Season N · 50 of 62 episodes" when `c.failed` (268). `retryTimer` asks again 30 s later (192-196, 245-247). `c.failed` is cleared on success (216). Not exercised on the device (there is no failing fixture). The retry's lifetime is a new issue: N1. |
| C4 LOW retry wipes settings | FIXED | `onSiteDone` (ScScene.brs:516-523) keeps the current settings when the new answer is empty. Class: the other value that retry rewrites, `accountQrs`, was already guarded in `onQrsDone` (526). |
| C5 LOW text promises a donation code | FIXED | `ScQrHint` (ScData.brs:443-447) adds the clause only when `accountQrs.items` is not empty. It is used at both quoted sites (ScScene.brs:689, ScAccount.brs:58). Class grep for "scan"/"donation code" in components and source: the Log in note is already hidden when there are no cards (ScSignIn `drawQrs`), and the Churches subtitle refers to church codes, which are always drawn. One refresh gap is left: N3. |
| C6 LOW cross-TV card contract | PARTLY | The label is now shown as the API sends it (ScQrCard.brs:57, no UCase; Decision 13; shot 23 reads "Scan to sign up"). The contract (order, 3-card cap, 198-px PNG in a 222 plate, line counts) is written into the report's Decision 13 and learnings for T27-T29, and routed to the knowledge-keeper. `docs/team/knowledge/*` did not change between the pins, so the app knowledge still says "the donate QR reads page_url from /public/donate" and "drop rows without name or link" until the keeper runs. |
| C7 LOW films/series fetched once | NOT | Deferred as a follow-up (report). Still LOW. |
| C8 LOW church hint wording | NOT (kept for the owner) | Decision 11 is unchanged. LOW, for the owner to decide. |
| C9 LOW Catch-up row-index shift | NOT (accepted) | It happens only when a list lands while the viewer is already on Catch-up. LOW. |
| C10 LOW page appended without a check | FIXED | `out.asked` is set on every path in `listEpisodes` (ScFilmTask.brs:102). `onEpisodes` appends only when `res.page = res.asked`, and otherwise stops (`c.pages = c.page`, ScSeries.brs:212-215). Edge cases: N2. |
| C11 LOW dead encode path, stale comment | FIXED | ScQrCard has no `url`, `encode`, `timer`, `drawnFor` or `modules` left (grep), and no ScQr.brs include. ScQr.brs is now included only by ScChurches.xml. The ScNet.brs:17-19 comment now says account-qrs replaces /public/donate. `check-scope.js` is still clean. |
| S1 LOW fixtures zip as a release | FIXED | deploy.ps1:83 writes `mysdatv-FIXTURES-dev-only.zip` when `-Fixtures` is set, and the install step uses the same `$zipPath`. `-Fixtures` with `-PackageOnly` is still allowed, but the name now cannot be mistaken for a release zip. |
| S2 LOW dot segments in hls_url | FIXED | `ScHlsOk` (ScData.brs) refuses `/.`, `/..`, a backslash and `%2e` in any case before the host and prefix test. This covers both callers (toEpisode, toFilm). Same class outside T26's scope: T16's `/play` Location check (ScFilmTask.brs:249) still uses `Instr(loc, "/vod/")`. It is same-host only and the Location comes from mysda, so this is a Note, not a finding. |

Device-found fixes (not earlier findings, checked anyway):
- **dev-1 (seasons zone focuses `m.seasonsGroup`):** correct, and the whole class is covered.
  - In ScSeries, `toZone("seasons")` and `failed()` now call `m.seasonsGroup.setFocus(true)`. No `m.top.setFocus` is left in ScSeries.
  - `onFocusChild` leaves focus on `m.top` only when focus arrives from outside the page, where the ancestor no-op cannot happen.
  - The other `m.top.setFocus(true)` calls in the repo (ScChannel.brs:312, ScSignIn.brs:128) release the child first with `setFocus(false)`, per [[setfocus-on-ancestor-does-not-reclaim]]. ScChannels, ScHome and ScNav are not T26 code.
  - Shots 19 and 20 show the pill lit with focus, then the row focused on S2 E1.
- **dev-2 (a new season starts at [0,0]):** `m.drawnSeason` makes the first draw of another season jump to [0,0]. A later page of the same season keeps the viewer's place through `ScApplyRows`. `onSeries` resets `m.drawnSeason`. Shot 20 confirms.

## Correctness findings
Earlier findings still open: C6 (LOW, PARTLY), C7, C8 and C9 (LOW, NOT). Their details are in the table above.

| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N1 | LOW | components/sc/screens/ScSeries.brs:192-196, 245-247; ScSeries.xml:23 | **The later-page retry has no cap and keeps running after the page closes.** A failed page 2+ restarts `retryTimer`. `onRetryTimer` calls `nextPage()`, which fails again and restarts the timer: one request every 30 s for as long as the server keeps failing. Nothing stops it when Back closes the page. `hideOverlays` sets `active=false`, but ScSeries does not observe `active`. So the hidden page keeps polling until another series is opened (`onSeries` stops both timers and bumps the generation, so a retry never fires for a different series). `seasonTimer` can also fire once after close, which is harmless. A season switch does not stop `retryTimer`, but its `nextPage()` then works on the current season and is guarded by `loading` and the last-page stop. | Observe `active`. On false, stop `retryTimer` and `seasonTimer` (keep the background `nextPage` chain only while a player opened from this page is up, if that is wanted). Cap the retries (for example 3, then leave "50 of 62" and retry on the next visit). |
| N2 | LOW | components/sc/screens/ScSeries.brs:212-215 | **Edge cases of the C10 stop.** (a) If the server returns `paging.page` as 0 or missing for page 1, then `res.page <> res.asked` and the code returns with nothing drawn and `c.pages = 0`. The note stays on "Loading episodes…" with no retry. `Paging.page` is required by the spec, so only a server that breaks the spec triggers this. (b) A stop on a later page leaves `c.failed=false`, so the title shows the old total (62) over 50 cards. | When `res.asked = 1`, trust the answer. On a later-page mismatch, set `c.total = c.root.getChildCount()` and redraw. |
| N3 | LOW | components/sc/screens/ScAccount.brs:107 (`onQrs`) | **The Account body text is not refreshed when the cards land.** `onQrs` redraws only the cards. The body's `ScQrHint(" or scan a code below")` is computed in `draw()`. If the cards arrive while Account is on screen (signed in, catch-up "no"), the cards appear but the sentence leaves out the code until the page is opened again. This is the reverse of C5 and only a wording gap. | Call `draw()` from `onQrs` as well (it is cheap). |
| N4 | LOW | ScPlayer.brs:231-242 (verification gap) | **AC2's end-of-episode handover is not proven on the device.** Shot 05 shows the next episode after Next was PRESSED. The automatic handover at the end, and the re-read of `findNext` at the end, are tested by no capture. [[hls-vod-never-reports-finished]] says this branch was found broken only by a temporary `startAt` near the end. | One device run with a temporary `startAt` about 5 s before the fixture episode's end. Read `/query/media-player` twice after the end and expect the next episode to be playing. Revert the build afterwards and grep it clean. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None new.

Checklist re-walked on the fix-round changes:
- **Secrets:** none added (grep).
- **Transport and fixture mode:** unchanged. The gate is still `IsDev()` plus the packaged key. The fixtures zip now has its own name (S1). `ScCatalogBase` calls still carry `Accept` only.
- **URLs from data:** `ScHlsOk` is tightened (S2). `ScMediaOk`, the account-qrs PNG pattern and `ScChurchPageOk` are unchanged.
- **Logging:** no new log lines with PII or URLs.
- **Dependencies:** none. The fixture server still uses only Node built-ins (now with a 14-season fixture).
- **WebView and Android manifest:** N/A (Roku).
- **Platform claim:** `platforms.yaml` was bumped to roku `verified` 2026-11-25 "+ T26". It is backed by the report's Device verification: Roku Express 3960X OS 16.0.4, screenshots 00-23, ECP `media-player-*.xml` with `state="play"`, `qr-decode.txt`, and device-log-1.txt with no BrightScript errors. The note says honestly that Movies and Series were proven on fixtures only. The claim matches the evidence, so this is not a finding (see Notes on timing).

## Plan coverage
1. **Catch-up holds Movies and Series: MET.**
   - Shot 01 (fixture): the Movies (2) and Series (4) rows come first, and the bad-slug fixture film is dropped.
   - `media-player-film.xml`: the movie plays (`state="play"`, 13.2 s of 634.6 s).
   - Shot 22 (live API): no rows; Catch-up starts at "Earlier today".
2. **Series, then seasons, then episodes, then play: MET.**
   - Shot 03: header, pills, episodes, lands on S1 E1.
   - `media-player-s1e1.xml`: the episode plays.
   - Shot 05 and s1e2.xml: Next plays S1 E2.
   - Shots 18 and log-2: page 2 loads in the background.
   - Shots 19 and 20: season switch focus and the season starting at E1.
   - Shot 21: many seasons.
   - The automatic handover at the end of an episode is proven in code only (N4).
3. **Empty and failure states: MET.** Shots 13 (404), 14 (no seasons) and 15 (500 with Try again focused). The "Loading…" note is in code. The later-page failure state (C3) is proven in code only.
4. **Churches QR = `page_url`: MET.** `qr-decode.txt`: shot 10 decodes to `https://mysda.itulix.com/churches/birmingham-first-sda-church`. The hint wording is still for the owner (C8).
5. **Account QR cards from the API: MET.** `qr-decode.txt`: shot 11 cards decode to `/register` and `/donate`. Shot 23 (live API) shows the labels as given, picture left and text right, side by side. Shot 12 shows the same cards on Log in. The 3-card layout is not seen (the API has 2).
6. **Fixtures: MET.** The device runs used `-Fixtures http://192.168.0.109:8787`, and normal build shots 22 and 23 show the live API.
7. **Device proof: MET** for every item AC7 lists. This is on fixtures for Movies and Series, because the API has none.

## Notes
- **Pin drift after dispatch:** `fixture-server-log-2.txt` gained one line (`22:41:14 GET /api/public/films -> 200`), timed after the pin (02:40:20 +04:00). It has no query string, which suggests a curl from the PC rather than the device. It is an evidence log; no source file changed.
- **Evidence timing:** the fix-round device shots (19-23, log-2 02:37-02:38 local) were taken 2-3 minutes before the pin. Their timeline matches the final code (the C2 page-2 request comes from the nextPage code, and labels are not upper-cased in shot 23). Nothing ties the installed build's hash to the pinned tree, though ([[confirm-what-you-are-actually-looking-at]]). The fixes made only in code (C4, C5, C10, S2) carry no device evidence anyway.
- **platforms.yaml timing:** it was bumped to `verified` before this re-review finished. The claim does match the evidence; the order is a process note only.
- **Report:** the report's fix-round table says C7 and C9 "NOT FIXED" and C8 "KEPT". They are counted here as open LOW findings. None of them blocks.
- **Static checks:** `node tools/check-scope.js` reports "scope check: clean" (re-run, read-only). bsc was not re-run (its harness builds a copy).

Knowledge applied: setfocus-on-ancestor-does-not-reclaim (summary), list-lookahead-recheck-on-page-land-and-last-page-stop, hls-vod-never-reports-finished, missing-aa-key-compared-with-boolean-is-a-type-mismatch, equal-value-field-writes-do-not-notify, review-findings-name-instances-the-fix-must-cover-the-class (summary), url-encoding-does-not-block-dot-segment-path-traversal (summary), confirm-what-you-are-actually-looking-at (summary)
Knowledge contradicted: none
