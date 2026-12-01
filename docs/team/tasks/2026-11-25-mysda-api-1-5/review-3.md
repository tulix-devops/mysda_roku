# Review: 2026-11-25-mysda-api-1-5 (T26), Rework 1: Movies & Series as their own tab

VERDICT: APPROVE

Reviewed: the rework's 17 files in the uncommitted working tree on `production-latest` at HEAD 8563c56, checked against `review-3-pin.txt` (sha256 of the pin file 328ad340d558e0e6c649f85cd316be7abda4224aa72ae052b1d47f189057b669). All 17 per-file hashes matched (`sha256sum -c`), and `git status --porcelain` (45 lines) matched the pin, both at the start and again just before writing. Pin: unchanged.

Scope: only the rework's files and hunks. The rest of the T16 + T26 round-1 rewrite was reviewed in review.md and review-2.md. I read the surrounding code where the rework depends on it: `ScApplyRows`/`ScInitRowList` (ScUi), the scene's `showScreen`/`focusPage`/`onKeyEvent`/overlays, `ScHttp`, and ScNav's key handler.

## Earlier findings (re-review only)
| ID | Status | Evidence |
|----|--------|----------|
| C1 MED pills do not scroll | FIXED (review-2) | Not touched by this rework. |
| C2 LOW back-to-back stops at page end | FIXED (review-2) | Not touched. |
| C3 LOW silent later-page failure (series page) | FIXED (review-2) | Not touched. |
| C4 LOW retry wipes settings | FIXED (review-2) | Not touched. |
| C5 LOW text promises a donation code | FIXED (review-2) | Not touched. |
| C6 LOW cross-TV card contract | FIXED | The card contract is now in app knowledge (`docs/team/knowledge/mysdatv-api-1-5-contract.md`, the account-qrs section: label as given, 198-px PNG in a 222 plate, no fallback, one retry). `mysdatv-public-api-churches-contract.md:98-99` marks the old donate and "drop rows" rules superseded. |
| C7 LOW films/series fetched once | PARTLY | **Fixed for the quoted case.** With no network at cold boot, both lists fail and `filmsState="failed"`. Showing the page asks again (ScMovies.brs:36), and so does Try again (ScMovies.brs:109-112 → ScScene.brs:563-565). device-log-3.txt shows `failed (0)` at boot, `failed (0)` when the page was shown, then `ok (7)` after Try again. Shots 36 and 37 show the failed page and the loaded rows. **Not fixed for the rest of the class:** a list that fails while the other list has content, or a later page that fails, is never asked again (new C-R2). |
| C8 LOW church hint wording | NOT (kept for the owner) | Decision 11 is unchanged. LOW. |
| C9 LOW Catch-up row-index shift | FIXED | **Catch-up:** no Movies/Series rows and no `filmsVersion` observer are left. A grep of `filmsVersion\|catFilms\|catSeries` in components/ and source/ finds only ScMovies and ScScene. ScCatchup.brs:87-89 builds "Earlier today" first; shot 33 confirms. **ScMovies:** the page is built once, when both lists have answered (ScScene.brs:577-605). `catFilms`/`catSeries` are written only in that pass, and only when non-empty. A retry runs only from `failed`, when there are no rows. So the row set never changes under a focused RowList. Shot 32: Back from the series page keeps focus on Fixture Chronicles. |
| C10 LOW page appended without a check | FIXED (review-2) | Not touched. |
| C11 LOW dead encode path | FIXED (review-2) | Not touched. |
| S1 LOW fixtures zip as a release | FIXED (review-2) | Not touched. |
| S2 LOW dot segments in hls_url | FIXED (review-2) | Not touched. |
| N1 LOW series retry has no cap and runs after close | FIXED (code spot-check; not in this pin) | `ScSeries.brs:93-96`: `onActive` stops `seasonTimer` and `retryTimer`. Lines 200-204: at most 5 retries, and only while `active`. |
| N2 LOW edge cases of the C10 stop | FIXED (code spot-check) | ScFilmTask.brs:120: a missing or 0 `paging.page` counts as the page asked for. ScSeries.brs:222-224: a mismatch sets the total to what has loaded. |
| N3 LOW Account body text not refreshed | FIXED (code spot-check) | ScAccount.brs `onQrs` now calls `draw()`. |
| N4 LOW auto-handover not proven | FIXED (device) | media-player-n4-e1.xml: `state="play"`, 15 116 of 20 000 ms. media-player-n4-after.xml: `state="play"` on a 1 800 000 ms item, so the next episode played with no key pressed. |

## Correctness findings
Earlier findings still open: C7 (LOW, PARTLY; its remainder is C-R2) and C8 (LOW, NOT).

| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| C-R1 | MED | docs/team/knowledge/mysdatv-api-1-5-contract.md:3, :39; platforms.yaml:8 | **The ports' contract still puts Movies and Series under Catch-up.** The summary and the "Films and Series" section say "Movies and Series under Catch-up" and "Catch-up has Movies and Series rows first". The file calls itself "the contract for Flutter/tvOS ports". Workers are told to read app knowledge before they build, so a T27-T29 worker following it would build the very layout the owner rejected ("Must be In separate tab"). The platforms.yaml roku note repeats the old placement. The claim itself is still backed: the tab is device-proven in shots 28-39. | Before T27-T29 are dispatched, update the contract (knowledge-keeper or now). Say: Movies & Series is its own capsule destination right after Catch-up, with the Movies and Series rows, the three empty states (loading / "No movies or series yet" / "Couldn't reach mySDAtv" + Try again), and a retry when the page shows while failed. Change the platforms.yaml note to match. |
| C-R2 | LOW | components/sc/ScScene.brs:586-601; components/sc/tasks/ScFilmTask.brs:31-49 | **Partial failures are shown as `ok` and never asked again** (C7 remainder). (a) Films answer 200 with items and the series call times out (code 0) or gets a 5xx. Then `n>0`, so `state="ok"`, `catSeries` stays invalid, and the Series row is missing for the whole session. `onFilmsRetry` acts only on `failed`, and the page shows no hint. (b) Page 1 of a list loads and page 2 fails. `listAll` returns `ok=false` with page 1's items, `n>0` gives `ok`, and the list is silently cut at 50. The report lists (a) as "not seen on device". | Keep `m.listsFailed` as a third state, for example `filmsState="partial"`. Then either retry the failed list once when the page next shows (the same path as `failed`), or show a small "Some titles couldn't load · Try again" note under the rows. |
| C-R3 | LOW | components/sc/screens/ScMovies.brs:62-64, 87-93 | **failed → empty while Try again holds focus leaves focus on the hidden pill Group.** `ok`/`empty` clear `m.failedOnce`, so `m.retry.visible=false`. `placeFocus()` then finds no rows and no visible pill, and does nothing. This is today's most likely real path: no network at boot, then Try again against the live API, which has 0 films and 0 series (shot 38's state). The viewer is not trapped. The Group has no handler, so keys go up from the focused hidden node: ScMovies returns false for OK/Left/Back, and the scene opens the capsule on Left/Back (ScScene.brs `onKeyEvent`). Rows that land later still take focus, because the page is in the focus chain. So the only effect is that focus sits on an invisible node. Not exercised on device. | In `placeFocus`'s final branch, when `m.retry.hasFocus()` and the pill is hidden, release it first and focus the page: `m.retry.setFocus(false)` then `m.top.setFocus(true)`. The order matters ([[setfocus-on-ancestor-does-not-reclaim]]). |
| C-R4 | LOW | components/sc/ScScene.brs:550-559, 577-583 | **`m.listsPending` has no way out if a list task never sets `done`.** A runtime error in the task thread is the only way `done` stays unset. The parse paths are type-guarded (`toFilm`/`toSeries`/`toInt` via `ScStr`), so this is unlikely. If it happens, the page says "Loading movies and series…" forever, and Try again is never offered because the state is `loading`, not `failed`. Before the rework, a dead list only meant a missing row. A slow network legitimately takes up to 10 × 15 s per list, so a watchdog must allow for that. | Optional hardening: a one-shot Timer of about 170 s started in `startFilms`. If it fires with `m.listsPending > 0`, drop the tasks, set `m.listsPending=0` and `filmsState="failed"`, and bump `filmsVersion`. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None.

Checklist walked on the rework's hunks:
- **Hardcoded secrets:** none. A grep for token/secret/password/Bearer/http:// in ScMovies.* finds nothing. The rework adds no keys or credentials.
- **Transport:** no new endpoints. Both lists still go to `ScCatalogBase()`: https mysda.itulix.com, or the dev fixture server only when `IsDev()` and the deploy-injected manifest key are both present (unchanged, review-2 S1). `ScHttp` keeps the CA bundle.
- **Logging:** one new line, `[ScScene] movies & series: <state> (<n>)`. It holds no PII, tokens or URLs. `listAll` logs only the key, status and count.
- **Injection / dynamic URLs:** no new data-driven URL. Cards still go through `toFilm`/`toSeries` with `slugOk`, `ScMediaOk`, `ScHlsOk` and `ScMysdaUrlOk`, all unchanged.
- **Dependencies:** none. `nav_movies.png` is generated locally by `tools/build-sc-assets.ps1` with System.Drawing (36×36 RGBA PNG, checked with `file`).
- **WebView, Android manifest, cleartext config, SharedPreferences storage:** N/A (Roku).
- **Platform claim:** the rework does not change `platforms.yaml`. Its note text is stale (C-R1), but the `verified` status stays backed by device evidence that now includes the tab (shots 28-39, media-player-tab-film.xml).

## Plan coverage
The plan predates the owner's rework, so AC1-AC3 are read as amended by the owner: Movies & Series is its own tab, not part of Catch-up.
1. **Movies and Series rows (now on their own tab): MET.**
   - Shot 30: the Movies (2) and Series (5) rows; focus on the first film; the capsule shows 7 icons with the clapperboard after Catch-up.
   - media-player-tab-film.xml: a film from the tab plays (`state="play"`, 8 633 of 634 567 ms); shot 35 shows the player chrome for "Fixture Film One".
   - Shots 33 and 39: Catch-up starts with "Earlier today", with no Movies or Series rows.
   - The evidence files are stamped 18:28-18:30 local time. The last code edits were at 18:25-18:26 (ScMovies, ScScene, ScFilmTask), so the shots come from the reviewed code. The device log's clock (14:27-14:30) matches this at +4 h.
2. **Series → seasons → episodes → play, from the tab: MET.**
   - Shot 31: the series page opens over the tab, with the capsule on Movies & Series.
   - Shot 32: Back returns to the tab with focus kept on Fixture Chronicles.
   - Episode playback and the automatic next episode carry over from round 1 (s1e1, s1e2, n4 xml).
3. **Empty and failure states: MET**, with gaps.
   - Shot 38 (live API): "No movies or series yet". The log shows films 200 (0), series 200 (0) → empty.
   - Shot 36: "Couldn't reach mySDAtv" with Try again lit.
   - Shot 37 and the log: Try again → ok (7), focus on the first film. Shot 37 looks like shot 30 by design. The log line `failed → ok` is what proves the transition.
   - Gaps: "Loading…" and "Trying again…" are proven in code only. The partial failure and failed → empty are not exercised (C-R2, C-R3).
4-6. Churches QR, Account QR cards, fixtures: not touched by the rework; MET in review-2.
7. **Device proof: MET** for the rework (table above). It is on fixtures for content, because the live API has none, and on the live API for the empty state.

## Notes
- **Nav geometry:** with 7 icons the capsule is 16·2 + 7·72 + 6·12 = 608 px tall. It starts at y 250, so the plate ends at 858 and the shadow at about 924. That is inside 1080 and above the title-safe bottom of about 972. Open labels start at x 138 (32 + 16 + 90). The 220-px box ends at 358, inside the 362 plate edge, and "Movies & Series" (207 px) ends at about 345. Shot 29 shows it fitting.
- **Double start:** `startFilms` is reached only from `finishBoot` (once, guarded by `m.booted`) and `onFilmsRetry` (only when `failed`). The `m.listsPending > 0` guard covers the page-show retry and an OK press landing together. Each attempt uses new Task nodes, so `result`/`done` always notify ([[skeleton-replacing-a-modal-loader-four-traps]] trap 4, [[equal-value-field-writes-do-not-notify]]). The tasks are kept in `m.filmsListTask`/`m.seriesListTask` until both answer.
- **`res.ok <> true` (ScScene.brs:580)** would be a runtime Type Mismatch if `result` were the field's default `{}` ([[missing-aa-key-compared-with-boolean-is-a-type-mismatch]]). Today it cannot be reached: `listAll` sets `result` with `ok` before `done` on every path. A typed check (`type(res.ok) = "roBoolean" or type(res.ok) = "Boolean"`) would make it robust.
- **Focus transitions checked in code:**
  - Rows landing while the page Group or the pill holds focus take focus (ScMovies.brs:83, 87-89; the rows are a sibling of the pill, so `setFocus` moves focus).
  - failed → loading keeps the pill visible and focused (`m.failedOnce`).
  - A hidden page never grabs focus (`isInFocusChain` guard, [[offscreen-screen-steals-focus]]).
  - Rows land while hidden → `m.dirty` only, so no pictures load behind Home ([[hidden-screen-first-fetch-races-the-landing-screen]]).
  - Left/Back from rows or the pill reach the scene, which opens the capsule.
  - OK on the pill is consumed on both edges ([[key-event-fires-on-both-down-and-up-edges]]).
- **Page-show retry and equal-value writes:** the page-show retry runs in `onActive`. Choosing Movies & Series again while already on it rewrites `active=true`, which does not notify, so it does not retry. Try again covers that case.
- **Unreviewed delta outside this pin:** ScSeries.brs and ScAccount.brs (the N1-N3 fixes, 02:45, after review-2) and the N2 hunk in ScFilmTask.brs had no reviewer before this one. Their hashes differ from review-2-pin. I spot-checked them above. A full read was outside this dispatch.
- **Static:** `node tools/check-scope.js` → "scope check: clean" (re-run, read-only). bsc was not re-run.

Knowledge applied: setfocus-on-ancestor-does-not-reclaim, offscreen-screen-steals-focus, equal-value-field-writes-do-not-notify, hidden-screen-first-fetch-races-the-landing-screen, skeleton-replacing-a-modal-loader-four-traps, missing-aa-key-compared-with-boolean-is-a-type-mismatch, async-gate-needs-generation-and-visible-state, key-event-fires-on-both-down-and-up-edges (summary), review-findings-name-instances-the-fix-must-cover-the-class (summary), a-cited-screenshot-must-show-the-finding-it-is-cited-for (summary)
Knowledge contradicted: none
