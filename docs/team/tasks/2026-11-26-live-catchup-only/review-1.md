# Review: 2026-11-26-live-catchup-only

VERDICT: APPROVE

Dispatcher scale: APPROVE WITH FIXES (no HIGH, one MEDIUM, four LOW; every acceptance criterion met).

Reviewed: the live-row part of the uncommitted working tree (edit-player.js pairs as applied) plus the two doc edits, sha256 c398c296ab549db7113d3d2ecd02079745f7593f0c0a5e00b5691a137f61d17a components/sc/ScPlayer.brs, 998e840f79159dc9701d89d955c6f41854398395601ad23422b74aa7d027ba78 components/sc/ScPlayer.xml, 342d242a9cc80456c01f1d7abdede25009974c341d8c18a9d9b196dfb0b8d08b docs/team/knowledge/mysdatv-api-1-5-contract.md, bb573b8a86d25a6a004dbd06b945972ebb5a28e42d29c8640782da7ba080f6d3 docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md; 50 entries in `git status --porcelain`; pin unchanged (all four hashes matched at the start and again before writing).

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| M1 | MEDIUM | components/sc/ScPlayer.brs:256-260, :410-414, :800 | **A rights holder can still be shown LIVE CHANNELS when the answer comes in while the panel is already down.** `m.rowPicked` goes true on any key (:800) and is only cleared in onItem or inside the hideChrome swap branch. The swap only happens if recordings exist *at the moment the panel hides*. Repro: the viewer presses any key, then the panel auto-hides (5 s, ScPlayer.xml:99) while recs = 0, and only then does the yes or the channel's recordings arrive (a slow or 500 check-purchase; or OK to a channel whose getdvr has not landed yet). onSession/onSched call `refreshRecs`, which keeps `m.row = "live"` because `rowPicked` is still true, though no hand is on the panel. The next key then shows the live-channels strip to a viewer with rights, and it only turns into recordings after another 5 s idle. That conflicts with the owner's "no live channels for a viewer with catch-up". It also leaves the late rule backwards: the swap is held back while nobody is using the row. Shots 05/06 test only the case where the answer arrives while the panel is up. This path was not run. | Treat "panel down" as "hand gone". In `hideChrome`, under `if m.mode = "live"`, set `m.rowPicked = false` unconditionally and keep the existing swap. Then a refreshRecs while the panel is hidden takes the recordings at once (the first key on a hidden panel still sets rowPicked before it reveals). Add one line to the doc's "A late answer" bullet: "if the panel is down when the answer arrives, it is the recordings at once". Re-run on device: key, wait 6 s, then rights, then Down, and expect recordings. |
| L1 | LOW | components/sc/ScPlayer.xml:9-12 | The file's header comment still says "Down / Up swap between "Recordings" and "Live channels"". The dev's leftover grep pattern (`Down for live`) missed it. | Reword to: a viewer with catch-up sees this channel's recordings only; Up/Down do nothing. |
| L2 | LOW | docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md:24-25, :67-72 | The old entry still says "A late "yes" must not swap the row once the viewer has pressed any key". The new SUPERSEDED note covers only the tab line and Up/Down. A port reading the old entry would build "never swap", but the new rule is "swap when the panel next hides". | Add to the 2026-11-26 note: "and the late-answer rule (now: swap when the panel hides)". |
| L3 | LOW | docs/team/knowledge/mysdatv-api-1-5-contract.md:206-207 (also old entry :45-46) | The doc says "Back, or the end of the last recording, returns to THAT channel live with the recording just watched highlighted". After Next (auto or the card), `playNext` changes `m.prog` only. ScScene.brs:897 builds the live item from `m.player.item.scProg`, which is the recording first opened. So the highlight lands on the first recording, not the one just watched. The code predates this task, but the rewritten section restates the claim for other TVs. | Either say "the recording first opened from the row" in the doc, or (separate task) have playNext update the item's scProg / give the scene the current prog. |
| L4 | LOW | docs/team/knowledge/mysdatv-api-1-5-contract.md:210-213 | The late rule depends on "the panel next hides" but the section never says when that happens: 5 s after the last key, never while the stream is errored (hideChrome returns early, ScPlayer.brs:248), and the first key on a hidden panel only reveals it. Another TV cannot match the timing from the doc alone. | Add "the panel hides 5 s after the last key (not while an error shows); the first key on a hidden panel only shows it". |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None. BrightScript diff, so the Android-only items are N/A: manifest, cleartext config, WebView, SharedPreferences, new dependencies. The items that apply were checked:
- Hardcoded secrets: none added.
- Plain-http endpoints: none added.
- Logging: the debug `? "[T26-DEBUG] rights asked at"` print is gone (`grep -rn -i T26-DEBUG|dbgT0|dbgTimer components source tools manifest` returns exit 1). No new print in the live-row code.
- Injection: no new dynamic URLs. `playRecording` still goes through ScCatchupItem and the scene's gate.
- Platform claims: platforms.yaml was not touched by this task (roku `verified` 2026-11-25, T26 note), and no commit was made.

## Plan coverage
- **With rights + recordings: recordings row only; Up/Down do nothing; Left/Right/OK as before.** MET.
  - Code: `refreshRecs` sets `m.row = "rec"` (:412-413) and drawRows shows only recRow (:418-420).
  - The Up/Down branch is gone. In the rec branch (:813-825) Up/Down fall through to `return true`.
  - Shots: 02 shows recordings only with no tab line. 03 has the same sha256 as 02 after Up/Down/Down. 04 shows Right moving the highlight to the third card. A byte-identical capture is weak proof that keys arrived, but the code confirms it.
- **Without rights: the live strip, no tab line, unchanged hint.** MET.
  - The removed `" · Up for recordings"` suffix only ever showed with recordings (:369-374).
  - Shots 01 and 07 show the strip with "Left / Right to switch · OK for the channel page".
  - Shot 08 equals 07 by hash. Note that Up also did nothing for a non-rights viewer before this change.
- **A late "yes" never swaps under the hand; it swaps when the panel next hides.** MET for the tested path: `refreshRecs` respects `rowPicked` (:412), and hideChrome swaps (:256-260). Shot 05 still shows the strip with Praise Him highlighted at 21:41:38; shot 06 shows recordings after the hide, at 21:41:49. See M1 for the panel-already-hidden path, where the row is held back while nobody is using it.
- **Back from a recording returns to that channel live, the recording highlighted.** MET by code reading, not re-run on device (the report says so).
  - ScScene.brs:895-898 sets `live.scRec`.
  - onItem sets `m.recKeep` and `rowPicked = false` (:126-129).
  - refreshRecs restores `recIndex`, so the row is recordings.
  - After Next, see L3.
- **Contract doc updated so other TVs match; the old entry's tab-line text marked superseded.** MET, with L2-L4. Every number in the section was checked against the code:
  - check-purchase `productId 15`, `collectionId null`: ScAuthTask.brs:96.
  - 2xx = yes, `data:false` = no: :120-123.
  - 401/403 = no, auth-refusal clears the session: :124-130.
  - Asked at boot: ScScene.brs:125-126. Asked again by the player when unknown or error: ScPlayer.brs:124.
  - 48 cap: ScScheduleTask.brs:103.
  - Hint at x 96, y 700, Bold 22, cText2: XML:70, brs:22.
  - Cards bottom at y 930, 22 apart, up to 6, 336x189 with glow, 240x135 at 0.72, r14: brs:432-526.
  - Bold 23/20 and SemiBold 20/19: :474-476, :511-512.
  - "Today · 8:30 PM": ScTime.brs:179.
  - Placeholder grab shows the logo: ScScheduleTask.brs:72-88.
- **Device: debug override of the access answer, reverted after.** MET.
  - device-log-1.txt has the eight `[T26-DEBUG]` lines and no error or crash lines.
  - The override is reverted: the grep above returns nothing, and `canWatchRecordings` (:380-382) matches the original body.
  - Shots 07-09 are from the normal build.

Removed-node check (the crash risk the dispatcher named): `grep -rn -i -E 'tabRec|tabLive|tabBar|drawTabs|"tabs"|findNode\("tabs' components source` returns exit 1. init no longer touches them, drawRows no longer calls `findNode("tabs")`, and the XML group is gone. Nothing else in components/ or source/ referenced them. bsc cannot catch a findNode on a missing id, so this grep is the evidence.

Stuck-state check: no state traps a rights holder.
- On the recordings row: Left/Right, OK and Back work.
- If the recordings drop to 0, refreshRecs puts the row back to live (:410-411).
- On the strip: Left/Right/OK work, and Back always closes (:794-797).
- Errored: the panel stays up, the strip or recordings still respond, and Back works.

hideChrome guards: the swap is behind `m.mode = "live"`. It never runs in catch-up or film mode, and radio never starts the hide timer (:244). The `m.errored` early return (:248) sits above it. Both nodes are children of `chrome` (XML:55-72), so the swap redraws out of sight.

## Notes
- Out of scope, but it interacts with the late swap: after a stream error, OK to another channel on the strip calls `showChrome` (:810) while `m.errored` is still true. playUrl clears the flag afterwards, so the hide timer does not run until the next key. The deferred swap then waits one key longer. This predates the task.
- The doc's rights rule describes the mysda path only. The old-sign-in (wchupload) path reads 2xx as yes only for `data:true` / `statusCode 200`, and 404 is also "no" (ScAuthTask.brs:110-133). Worth one clause for ports.
- The bsc runs (21:37) predate the captures (21:40-21:43) and the revert. The code reviewed is the reverted state. I did not re-run bsc (report-only), but the revert removes only the debug lines.
- No commit and no branch exist. The commit waits on the owner's branch answer, as reported.

Knowledge applied: spec-once-x-show-y-rules-can-erase-the-main-case (the "never swap once a key was pressed" rule traced through the panel-hidden path: M1), a-cited-screenshot-must-show-the-finding-it-is-cited-for (shots 01-09 opened at full size and matched to their branches; capture times checked against the run order; 02=03 and 07=08 confirmed by sha256), review-findings-name-instances-the-fix-must-cover-the-class (summary; removed-node and stale-wording greps run across components/ and source/, which found L1), key-event-fires-on-both-down-and-up-edges (summary; onKeyEvent returns on `not press` first), mysdatv-live-recordings-and-qr-contract, mysdatv-api-1-5-contract
Knowledge contradicted: none
