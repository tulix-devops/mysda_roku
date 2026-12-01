# report-roku — T26: mySDAtv Roku on mySDA API 1.5.0

## STATUS
DONE (rework 1: Movies & Series in its own tab, device-verified; review-3 APPROVE). review.md APPROVE, review-2.md APPROVE (N1-N3 fixed, N4 proven on device). Code reviewed (review.md: APPROVE, 0 HIGH,
1 MED + 11 LOW + 2 LOW security); fix round applied; device-verified on the dev
Roku (Express 3960X, OS 16.0.4) with fixtures AND against the live API.
**Movies and Series are verified with local fixtures only — the live API has 0
films and 0 series (2026-11-25), so nothing is proven against real content.**
Nothing committed, nothing pushed.

## BRANCH
Pre-approved name `solo/2026-11-25-mysda-api-1-5`, **not created**: `git switch -c`
was refused twice by this session's permission classifier (auto mode,
"Destructive or Unwanted Actions"). The work sits uncommitted on `production-latest`
(8563c56) on top of T16's 24 uncommitted files. `git switch -c
solo/2026-11-25-mysda-api-1-5` carries all of it over unchanged.

## Summary
API 1.5.0 (spec https://mysda.itulix.com/api/public/openapi.json, measured
2026-11-25: films 0, series 0, account-qrs 2, churches 237 all with page_url;
films and episodes are always FREE, play `hls_url`, no sign-in):
1. **Catch-up has Movies and Series** rows (first on the screen, left out while
   empty); Home's T16 "Films" row is gone. A movie plays its `hls_url`.
2. **Series page** (new `ScSeries`, an overlay like the channel page): poster,
   SERIES · genre · year, name, "N seasons · M episodes", description; one pill per
   season (`/public/series/{slug}`), scrolling when they pass the safe width; the
   season's episodes as a row (`/episodes?season=N`, 50 a page; the rest of the
   season loads page by page in the background, 10 pages max). OK plays; the
   player's Next and end-of-episode play the next episode. States: loading, no
   episodes, 404 "isn't available any more", network "Try again", later page
   failed "50 of 62 episodes" + quiet 30-s retry.
3. **Church QR = `page_url`** (whole value `https://mysda.itulix.com/churches/<slug>`);
   `youtube_url`/`embed_url` never read; hint "Scan with your phone to open the
   church's page".
4. **Account QR cards from `/public/account-qrs`**: one card per item, API order,
   `label` (as given, small) above `title`, then `description`, beside the server
   PNG (picture left, text right), side by side — on Account and Log in. The two
   hard-coded codes, the on-device encode path and the `/public/donate` lookup are gone.
5. **Fixtures (dev only)**: `deploy.ps1 -Fixtures http://<pc>:8787` adds
   `sc_fixture_base` to the packaged manifest only (zip `out/mysdatv-FIXTURES-dev-only.zip`);
   honoured only when `roAppInfo.IsDev()`; lists then come from `tools/fixture-server.js`.

## Files changed (on top of T16's uncommitted files)
- `components/sc/tasks/ScFilmTask.brs/.xml` — `listAll` (paged), kinds `series`,
  `seriesDetail`, `episodes` (result carries `asked`); `toSeries`, `toEpisode`;
  films use `ScHlsOk`/`ScMediaOk`; base `ScCatalogBase()`.
- `components/sc/screens/ScSeries.brs/.xml` — new Series page.
- `components/sc/screens/ScCatchup.brs/.xml` — Movies + Series rows first.
- `components/sc/screens/ScHome.brs` — Films row and its observer removed.
- `components/sc/ScScene.brs/.xml` — `seriesPage` overlay (`overlayUp`,
  `hideOverlays`, `onOpenSeries`), series list after boot, `onQrsDone` →
  `m.global.accountQrs` (one retry after 30 s; an empty settings answer never
  replaces good settings), needSub text via `ScQrHint`.
- `components/sc/ScPlayer.brs` — episode line from `scLine`, next card `S1 E4`,
  `findNext` for an episode, `m.next` re-read at the end.
- `components/sc/screens/ScChurches.brs/.xml`, `tasks/ScChurchTask.brs/.xml` — page_url;
  `hostOf`/`hostIs` removed.
- `components/sc/widgets/ScQrCard.brs/.xml` — `png` (shown once loaded), `cardW`;
  `url`/encode path, `modules`, timer and ScQr include removed; label not upper-cased.
- `components/sc/screens/ScAccount.brs/.xml`, `ScSignIn.brs/.xml`, `source/ScLinks.brs` —
  `ScAccountQrsDraw(row)`.
- `components/sc/tasks/ScSiteTask.brs/.xml` — `accountQrs()` → field `qrs`; donate call removed.
- `source/ScData.brs` — `ScSeriesCard/Line/Tag`, `ScEpisodeCard`, `ScEpisodeItem`,
  `ScChurchPageOk`, `ScQrHint`, `ScFixtureBase`, `ScMediaOk`, `ScHlsOk`; film tag = length.
- `source/ScGlobals.brs` — `catSeries`, `openSeries`, `accountQrs`.
- `source/ScNet.brs` — `ScCatalogBase()`, header.
- `source/ScUi.brs` — card action `series2`.
- `tools/deploy.ps1` — `-Fixtures`, own zip name.
- `platforms.yaml` — roku verified 2026-11-25 (note: fixtures only for Movies/Series).
- Task folder: `plan.md`, this report, `review.md`, `review-pin.txt`, `qr-decode.txt`,
  `media-player-*.xml`, `device-log-1.txt`, `fixture-server-log*.txt`,
  `tools/fixture-server.js`, `screenshots/` (26 device captures).

## Decisions (owner away; routine calls taken and recorded)
1. Movies and Series rows go FIRST on Catch-up (free to everyone; the recording rows run to 9).
2. Empty state: no Movies/Series rows while the API has none (today) — device: shot 22.
3. The T16 Home "Films" row is removed (spec: under Catch-up).
4. A series opens its own page (overlay, like the channel page).
5. The page lands on the first episode once it has loaded.
6. The whole season loads in the background (10 pages = 500 max) instead of a
   focus lookahead, so back-to-back viewing never stops at a page end (review C2).
7. An episode without a playable mysda `/vod/` hls_url (no dot segments) is
   dropped; a film without one still goes through `/play` (T16 path).
8. Film card tag = its length (1.5.0 has only FREE).
9. Account cards on Account AND Log in; none when the API returns none or fails
   (no hard-coded fallback, it would differ from the other TVs); one retry after 30 s.
10. Card PNG at `&size=198` (1:1 in the 222-px plate on 1080p). At most 3 cards;
    three are narrowed to 492 px.
11. Church hint "Scan with your phone to open the church's page" (review C8: owner may reword).
12. Fixture mode by packaged-manifest key + `IsDev()`, never a launch parameter.
13. Card `label` shown exactly as the API sends it (was upper-cased): the same
    text on every TV. **Cross-TV note for T27/T28/T29:** label as given, picture
    198 px in a 222 white plate on the left, title 2 lines, description 3 lines.

## Verification
- `node tools/check-scope.js` → "scope check: clean" (after the fix round too).
- brighterscript 0.73 (`2026-11-23-roku-api-rewrite/tools/bsc-check.sh`) on a fresh
  copy: 0 errors on 55 files; with the plant "Found 2 errors" — 2 of 2 plants
  caught. First run found a real error: a function named `run` (renamed `ask`).
- Fixture server (curl): series 200; season 2 page 2 = 12 episodes
  `{page 2, per_page 50, total 62, pages 2}`; poster PNG 200.
- Screenshot-integrity tool: Roku captures are JPEG, it checks PNG only ("0 PNGs,
  26 other files not checked"); every capture was opened and read instead.

## Device verification (dev Roku 192.168.0.106, 2026-11-25, LOCK roku held)
Fixture build (`-Fixtures http://192.168.0.109:8787`):
| Shot | What it proves |
|---|---|
| 01 | Catch-up: Movies (2) and Series (4) rows first; the bad-slug fixture film dropped |
| 02 + `media-player-film.xml` | Movie plays: `state="play"`, position 12.6 s of 634.6 s |
| 03 | Series page: header, Season 1 / Season 2 pills, 3 episodes, lands on S1 E1; E2 has its own picture |
| 04 + `media-player-s1e1.xml` | Episode plays (`state="play"`), line "Fixture Chronicles · Season 1, episode 1 · 10 min", Next card "Chapter 2 · S1 E2" |
| 05 + `media-player-s1e2.xml` | Next pressed: S1 E2 plays (duration 1 800 000 ms), Next card S1 E3 |
| 06, 09, 17a | **Bug found**: after the player, Up lit the pills but focus stayed in the row (setFocus on an ancestor is a no-op), so Left/Right moved the row |
| 07/08c | **Bug found**: a new season opened at the old season's position (S2 E3) |
| 18 | Season 2 page 2 loaded (server log: page=2 at 22:32:56), focus at S2 E49 |
| 13, 14, 15 | 404 "This series isn't available any more."; no seasons "No episodes to watch yet."; 500 "Couldn't reach mySDAtv…" with a focused Try again |
| 19, 20 | **Fixed**: play → Back → Up → Right switches to Season 2 with focus on the pill; the row starts at S2 E1; Down lands on E1 |
| `fixture-server-log-2.txt` | **Fixed (C2)**: season 2 page 2 asked 1 s after page 1, no scrolling |
| 21 | **Fixed (C1)**: 14 seasons, Season 14 inside the safe area, earlier pills slid under the fade |
| 10 + `qr-decode.txt` | Church QR decodes to `https://mysda.itulix.com/churches/birmingham-first-sda-church`; hint and link shown |
| 11 + `qr-decode.txt` | Account cards: "Create an account & subscribe" decodes `https://mysda.itulix.com/register`, "Donate to mySDAtv" decodes `https://mysda.itulix.com/donate` |
| 12 | Log in shows the same two cards (taken before the label change; same component) |
Normal build, live API:
| 22 | Catch-up with NO Movies/Series rows (API: 0 and 0): starts at "Earlier today" |
| 23 | Account cards from the live API, labels as given ("Scan to sign up", "Scan to give") |
`device-log-1.txt`: `series <- 200 (4)`, `films <- 200 (2)`, `account-qrs <- 200 (2 cards)`,
`episodes … s 2 p 1 <- 200 (50; page 1/2)`; no BrightScript error or crash in the log.
Not seen on device: the 3-card layout (API has 2), a failed later page (C3 path),
the QR retry timer, the needSub/"or scan a code below" wording (needs a signed-in
account without catch-up), real mySDA films/episodes (none exist).

## Review findings (review.md) — fix round
| ID | Sev | Outcome | Evidence |
|---|---|---|---|
| C1 | MED | FIXED — pills slide so the chosen one stays ≤ x 1736 | shot 21 (14 seasons) |
| C2 | LOW | FIXED — whole season loads in the background; player re-reads `next` at the end | server log page 2 one second after page 1 |
| C3 | LOW | FIXED — later-page failure: title "N of M episodes", retry 30 s later | code only (no failing fixture) |
| C4 | LOW | FIXED — empty settings never replace good ones | code only |
| C5 | LOW | FIXED — `ScQrHint`: the code is mentioned only when cards exist | code only |
| C6 | LOW | → knowledge-keeper (cross-TV card contract, app knowledge) | step 6 |
| C7 | LOW | NOT FIXED — lists fetched once per launch; a failure looks like empty (same as T16's films) | follow-up candidate |
| C8 | LOW | KEPT — owner may reword the church hint | Decision 11 |
| C9 | LOW | NOT FIXED — focus row shift happens only if the lists land while the viewer is already on Catch-up, seconds after boot | accepted |
| C10 | LOW | FIXED — a page is appended only when `res.page = res.asked` | code |
| C11 | LOW | FIXED — encode path and stale donate comment removed | code |
| S1 | LOW | FIXED — fixtures build writes `mysdatv-FIXTURES-dev-only.zip` | deploy output |
| S2 | LOW | FIXED — `ScHlsOk` refuses `/.`, `\`, `%2e` | code |
| dev-1 | — | FIXED — seasons zone focuses its own Group (setFocus on an ancestor no-op) | shots 19, 20 |
| dev-2 | — | FIXED — a new season jumps to its first episode | shot 20 |

## Review-2 (review-2.md: APPROVE) — new findings
| ID | Sev | Outcome | Evidence |
|---|---|---|---|
| N1 | LOW | FIXED — `onActive` (active=false) stops seasonTimer and retryTimer; later-page retries capped at 5 | code (self-checked delta, ~20 lines, no new URL/data surface) |
| N2 | LOW | FIXED — task treats a missing/0 `paging.page` as the page asked; a page-mismatch stop sets the total to what is loaded and redraws | code |
| N3 | LOW | FIXED — Account `onQrs` redraws the body text too | code; the clause shows only for a signed-in account without catch-up (not reachable on device) |
| N4 | LOW | PROVEN on device — fixture S1 E1 is a 20-s playlist (`/fx/short.m3u8`, two segments of the public test stream); with no key pressed, its end handed over to S1 E2 | `media-player-n4-e1.xml` (play, 15 s of 20 000 ms), `media-player-n4-after.xml` (play, duration 1 800 000 ms), shot 25 ("Chapter 2", Next card S1 E3) |
For N4, dev mode's `ScHlsOk` also accepts a playlist on the fixture server
(`ScMediaOk`); with fixtures off it is unchanged (mysda `/vod/` only).
After the run the normal build was reinstalled (no fixture key on the device)
and the fixture server stopped. Static checks after the round: scope check clean,
bsc 0 errors (2 of 2 plants caught).
Device hiccup on record: one relaunch booted slowly (13.7 s, network) and keys
sent too early led to `EXIT_USER_NAV` (`device-log-2.txt`) — driving, not the app;
redone after a screenshot showed Home up (shot 26).

## Learnings candidates
- **setFocus on the screen Group while a child list holds focus does nothing** —
  the KB entry `setfocus-on-ancestor-does-not-reclaim` existed and was not applied;
  the tell on device: the pill painted "lit" while the row's card still glowed.
  Give each zone its own focusable node.
- **Cross-TV Account QR card contract** (label as given, 198-px PNG in a 222 plate
  left, title 2 lines, description 3 lines, API order, max 3, none on failure).
- A RowList keeps its old item index when its content is replaced: jump to [0,0]
  when the list's MEANING changes (another season).
- Node edit scripts: `String.replace` treats `$'` in the replacement as "text after
  the match" (a PowerShell regex ending `$'` duplicated half a file) — use a replacer
  function; Git Bash heredocs collapse `\\` and can fail on long bodies — write the
  script with the Write tool.
- Dev-only fixture switch pattern: packaged-manifest key + `roAppInfo.IsDev()`,
  injected by the deploy script, own zip name.

## Blockers
- Branch not created (permission classifier). Needs the owner.

Knowledge applied: list-lookahead-recheck-on-page-land-and-last-page-stop (opened: the
retry and last-page-stop rules), secondary-feed-must-not-join-the-boot-gate (summary),
hidden-screen-first-fetch-races-the-landing-screen (summary: cards draw only when the page shows),
reserved-words-and-name-collisions (summary; bsc caught `run`),
node-fields-read-back-as-double (summary: `skey`/`Int()` on season numbers),
missing-aa-key-compared-with-boolean-is-a-type-mismatch (summary: `m.pngObserved` initialised),
bsc-zero-errors-can-mean-zero-files-checked (summary: plant run),
roku-media-player-query-proves-playback (summary: ECP media-player as playback proof),
setfocus-on-ancestor-does-not-reclaim (summary, applied only after the device showed the bug),
verify-on-device-not-in-the-compiler (summary)
Knowledge contradicted: none

## Knowledge harvest
knowledge-keeper (LOCK kb held through the commit):
- Portfolio, committed as agent-team `b579a44` (kb-lint 0 errors; main ahead of origin by 1; not pushed):
  new `dev-roku/dev-only-fixture-build-and-short-vod-for-auto-next`; extended
  `dev-roku/setfocus-on-ancestor-does-not-reclaim` (6th sighting),
  `dev-roku/rowlist-rowitemfocused-fires-on-content-set` (index kept on content swap),
  `dev-roku/list-lookahead-recheck-on-page-land-and-last-page-stop` (background season load, page check, retry cap),
  `shared/perl-string-interpolation-corrupts-dart-source` (JS `$'` in a replacement).
- App layer (uncommitted, in this repo): new `docs/team/knowledge/mysdatv-api-1-5-contract.md`
  (cross-TV Account card contract, church page_url, Movies/Series); SUPERSEDED blocks in
  `mysdatv-public-api-churches-contract.md` and `mysdatv-live-recordings-and-qr-contract.md`.
- Keeper's proposal (not acted on): a review-checklist line for Roku multi-zone screens,
  "does any setFocus(true) target an ancestor of the node that holds focus now?".
- Portfolio report: `scan.js --repo mysdatv` answered "no such directory under D:\Tulix"
  (the scanner only walks D:\Tulix; this repo is D:\Roku\mysdatv), so mysdatv is not in it.

## Rework 1 — Movies & Series in their own tab (owner, 2026-11-25)
Relayed by the coordinator, verbatim: "I reviewed the screens they are fine with one
caveat, Movies and series Must be In separate tab".

**Decision (owner away; routine):** ONE new capsule destination, "Movies & Series",
holding both rows, placed right after Catch-up (the owner's first spec put them
together, and "after Catch Up" for mobile). Catch-up is back to recordings only.

Files (on top of the round above):
- NEW `components/sc/screens/ScMovies.xml/.brs` — title "Movies & Series", subtitle
  "Films and series from mySDAtv"; rows Movies, Series (a row with nothing is left
  out). With no rows, by `m.global.filmsState`: loading "Loading movies and
  series…"; empty "No movies or series yet" + "Films and series from mySDAtv show
  here as soon as they're added."; failed "Couldn't reach mySDAtv" + a focusable
  Group `retry` holding a "Try again" ScPill (its own focus node, KB
  setfocus-on-ancestor-does-not-reclaim). After a failure the pill stays (note
  "Trying again…") while the lists are asked again, so focus never sits on a hidden
  node mid-retry. The page also asks again each time it shows in the failed state.
- NEW `images/png/sc/nav_movies.png` (36×36 clapperboard) from
  `tools/build-sc-assets.ps1` (new `New-Glyph 'nav_movies'`). Built into a scratch
  folder and compared: every other generated asset is byte-identical; only the
  new file was copied in.
- `ScNav.brs/.xml` — 7 destinations: … catchup, **movies**, churches, account; label
  box 200 → 220 ("Movies & Series" measures 207 px in Plus Jakarta Sans Bold 27;
  224 px to the open plate's edge).
- `ScScene.brs/.xml` — `<ScMovies id="movies">`; `screenNames` has "movies";
  `startFilms` (guarded by `m.listsPending`) sets `filmsState = "loading"`; ONE
  handler `onListDone` waits for BOTH lists, then sets catFilms/catSeries,
  `filmsState` ok | empty | failed and bumps `filmsVersion` once
  (closes review C9: no rebuild between the two answers). `onFilmsRetry` reruns
  both lists only when failed (closes C7: lists now retry).
- `ScFilmTask.brs/.xml` — list kinds also set `result { ok, status }`.
- `ScGlobals.brs` — `filmsState`, `filmsRetry`.
- `ScCatchup.brs/.xml` — Movies/Series rows and the filmsVersion observer removed.
- Comments only: `ScData.brs`, `ScUi.brs`, `ScHome.brs`, `ScSeries.xml`.

Static: brighterscript 0 errors on the real tree (57 files in the checked copy,
ScMovies included); plant run 2 of 2 errors caught; `check-scope.js` clean.

Device (LOCK roku held; released after):
| Shot / file | What it shows |
|---|---|
| 28-boot | capsule with 7 icons, clapperboard after Catch-up |
| 29-nav-movies | open capsule: "Movies & Series" fits, focused |
| 30-movies-tab | fixtures: Movies (2) and Series (5) rows, focus on the first film |
| 31-series-from-tab | Series page opened from the tab |
| 32-back-to-tab | Back returns to the tab, focus kept on Fixture Chronicles |
| 33-catchup-no-movies | Catch-up starts with "Earlier today"; no Movies/Series |
| 35-after-select, media-player-tab-film.xml | film from the tab plays: `state="play"`, 8 633 ms |
| 36-tab-failed | server stopped: "Couldn't reach mySDAtv", Try again lit; device-log-3 shows the page asked again on showing (2 × failed) |
| 37-try-again-ok | server back, Try again → rows land, focus on the first film (log: failed → ok (7)) |
| 38-live-empty | LIVE build: "No movies or series yet" (log: films 200 (0), series 200 (0) → empty) |
| 39-live-catchup | LIVE build Catch-up, recordings only |
The normal (live) build is left installed; the fixture server is stopped.

Not seen on device: the "Trying again…" note (the retry answered too fast to
capture); a list that partly loads (one fails, one has content → shown as ok
without the failed row). Minor, pre-existing: the 20-s fixture episode badge reads
"0 MIN" (real episodes are minutes long).

For the other TV workers (T27/T28/T29): Movies & Series is its own tab right after
Catch-up, with the three empty states above.

## Review-3 (review-3.md: APPROVE, 0 HIGH) — rework
- C9 FIXED; C7 PARTLY (whole failure retries; a partial failure does not, C-R2).
- **C-R1 MED — FIXED**: `docs/team/knowledge/mysdatv-api-1-5-contract.md` (summary and the
  Films and Series section) and `platforms.yaml` note now say Movies & Series is its own
  tab after Catch-up, with its three states. grep "Catch-up" in both: only the new wording.
- C-R2 LOW (partial failure shown as ok, not retried), C-R3 LOW (retry ending EMPTY
  leaves focus on the hidden Try again; keys still bubble, Left/Back reach the capsule),
  C-R4 LOW (no watchdog if a list task never sets `done`): **deferred, recorded** — each
  needs another device round for a corner case; none strands the viewer.
- The reviewer notes the N1–N3 fixes (ScSeries, ScAccount, ScFilmTask N2) were only
  spot-checked, never fully re-reviewed.

## Knowledge harvest — rework (LOCK kb held through the commit)
Portfolio commit `ad6b4ec` (agent-team main, ahead 3 of origin, not pushed; only
`knowledge/` staged - other sessions' files left alone). Extended:
`orchestrator/shared-contract-can-change-mid-run` (a moved feature must update the
contract note and platforms.yaml in the same change; C-R1),
`dev-roku/setfocus-on-ancestor-does-not-reclaim` (a focused node that hides; C-R3),
`dev-roku/secondary-feed-must-not-join-the-boot-gate` (two parallel lists, page built
once both answer; ok/failed per list; C9, C-R2). Rejected: the scratch asset rebuild.
Proposed skill line (not applied): "Rework changes a layout or contract? grep the old
wording in docs/team/knowledge and platforms.yaml before reporting."
App layer: `mysdatv-api-1-5-contract.md` updated by the worker (Review-3 above).
