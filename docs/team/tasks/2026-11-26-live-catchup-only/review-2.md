# Review: 2026-11-26-live-catchup-only (re-review 2)

VERDICT: APPROVE

Dispatcher scale: APPROVE (no HIGH, no MEDIUM. Two LOW doc follow-ups: L3 still PARTLY, and new N1).

Reviewed: the live-row part of the uncommitted working tree on production-latest (HEAD 8563c56), after the edit-review-1-fixes.js pass.
- Hashes: sha256 a1904065e0523ca206f211e18cae97f2eb5f16900c65f65b6cabc8aa8337eff5 components/sc/ScPlayer.brs, d487ab8b0a35e5fd1b912062b1df58481c9fb4e185e99c3b4d7c3f9e5831fe26 components/sc/ScPlayer.xml, 787240270a5b2d4a94c463c1e89d0061b506e27ffe0197ab7ae95c79a1a561f7 docs/team/knowledge/mysdatv-api-1-5-contract.md, ef063e881d3c5f2b673cd59e3ee255f4259cbe5b503f6235db655cdb113180f7 docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md.
- Source listing: 50 entries in `git status --porcelain`.
- Pin unchanged: all four hashes matched the dispatch pin at the start and again just before writing.

## Earlier findings (re-review only)
| ID | Status | Evidence |
|----|--------|----------|
| M1 | FIXED | The code: `hideChrome` returns for non-live modes (ScPlayer.brs:252), then sets `m.rowPicked = false` with no condition (:256), then swaps to recordings if any exist (:261-264). I tested this beyond the quoted path; details are in the paragraph under this table. On device, shot 10 (21:49:35) shows recordings only, highlight on the first card, hint "Left / Right to choose · OK to watch this recording". Run A in device-log-2.txt:121-132 has the refreshes at 0 / 0.875 / 2.125 / 6.25 / 7.75 s and the yes at 10.5 s. The 7.75 s refresh came after the ~7 s hide and found no rights, so the row stayed the strip. Then the 10.5 s onSession found `rowPicked` false and took the recordings while the panel was hidden. Before the fix this showed the strip. Regression run B (log :172-183, yes at 10.5 s with keys at 2/5/8/~11.5 s): shot 11 (21:49:56) keeps the strip under the hand with "OK to watch 3ABN Praise Him", and shot 12 (21:50:08) shows recordings after the hide. Timing: the fix edits are at 21:48:39, and the pre-debug snapshot `scratchpad/ScPlayer.brs.before-debug` (21:48:52) is byte-identical to the pinned file (same sha256 a19040…). The final revert is at 21:50:20, so shots 10-12 ran the pinned code plus only the canWatchRecordings override. |
| L1 | FIXED | ScPlayer.xml:9-12 now reads "ONLY this channel's recordings there instead (no live channels, no tab line: owner, 2026-11-26)". Class grep `tabRec\|tabLive\|tabBar\|drawTabs\|"tabs"\|findNode("tabs\|Up for recordings\|Down for live\|Down / Up` over components/ and source/ returns exit 1. |
| L2 | FIXED | mysdatv-live-recordings-and-qr-contract.md:71-74: the 2026-11-26 SUPERSEDED note now carries the changed late-answer rule: never under a moving hand, applied when the panel hides, and at once if the panel is hidden. The old line :24-25 sits under that note. |
| L3 | PARTLY | The new section is fixed: mysdatv-api-1-5-contract.md:206-208 says "the recording opened from the row highlighted (after Next, Roku still highlights the first one opened…)". Code check: ScScene.brs:897 uses `item.scProg.scRec`. But review-1 L3 also named the old entry: mysdatv-live-recordings-and-qr-contract.md:45-46 still says "with the recording just watched highlighted". Neither SUPERSEDED note amends that line, and the 2026-11-25 note (:82-83) even says "The Recordings row rules above still stand". This stays a current finding at LOW. |
| L4 | FIXED | mysdatv-api-1-5-contract.md:211-217 adds the panel rule and the hidden-panel case. Each part checked against the code: "hides 5 s after the last key" (ScPlayer.xml:99 `duration="5" repeat="false"`; showChrome restarts the timer, brs:241-245). "Never while an error shows" (brs:244, :248). "The first key on a hidden panel only brings it back" (brs:806-812). "An answer while hidden applies at once" (brs:256 + :416). |

**M1 tested beyond the quoted path.**
- Every write of `m.rowPicked`: init false (:62), onItem live false (:126), hideChrome false (:256), and onKeyEvent true on any non-Back key in live mode (:804). No other component or source file touches it (grep exit 1).
- Every write of `m.row`: init (:61), onItem (:125), hideChrome (:262), and refreshRecs (:415 when recordings are 0, :417 when not picked).
- `m.chrome.visible = false` appears only in hideChrome (:251). So in live mode the invariant holds: the panel is hidden, therefore `rowPicked` is false. The one exception is the errored state, where the panel never hides (see Notes).
- Every caller of refreshRecs:
  - onItem (:129): rowPicked was just reset, so the row goes to recordings at once, with recKeep restoring the highlight.
  - onSched (:273) and onSession (:281): honour rowPicked, which is now false whenever the panel is down.
  - Channel switch in onKeyEvent (:846-850): only reachable with the panel up, because the first key only reveals it. rowPicked is true from that OK, so the strip stays until the hide, then swaps (see N1 for the doc side).
- When recordings disappear (sign-out, or a no-rights answer), refreshRecs forces the row to "live" whatever rowPicked holds (:414-415), and drawRows shows the strip. No stuck state.
- A channel change clears `m.recs` and `m.recKeep` (:846-847), so nothing carries over across channels.
- Other modes: catch-up and film return at :252 before touching rowPicked, a paused recording returns at :250, and radio never starts the timer (:244).

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| L3 | LOW | docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md:45-46 | Carried over from review-1 (PARTLY). The old entry still promises "the recording just watched highlighted". Roku highlights the recording first opened from the row (ScScene.brs:897 reads `item.scProg`; `playNext` changes only `m.prog`, ScPlayer.brs:732). A port reading this entry builds the opposite. | Add to the 2026-11-26 SUPERSEDED note: "and Back highlights the recording opened from the row, not the last one watched after Next (see the api-1-5 section)". Or reword :45-46 the same way. |
| N1 | LOW | docs/team/knowledge/mysdatv-api-1-5-contract.md:200-201, :213-217 (code: components/sc/ScPlayer.brs:804, :846-850) | When a rights holder on the strip presses OK on another channel, `rowPicked` is already true from that OK. refreshRecs therefore keeps the strip even if the new channel's recordings are already loaded, and the row turns into recordings only when the panel hides 5 s later. The doc says "Switching channel from the live row loads the new channel's recordings", and its late-answer bullet speaks only of answers *arriving*. A port could reasonably swap to recordings on the switch. The Roku behaviour is consistent with the "never under the hand" rule; only the contract is silent about it. Reachable when the viewer reached the strip because the old channel had no recordings or the yes came late. | Add one clause to :200-201: "the row stays the live row until the panel next hides, then becomes the new channel's recordings (the OK that switched counts as a hand on the row)". |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None. This is a BrightScript diff, so the Android-only items (manifest, cleartext config, WebView, SharedPreferences storage, new dependencies) are N/A. Items that apply:
- Hardcoded secrets: none added by the fix pass. It touched only hideChrome, an XML comment and two docs.
- Plain-http endpoints: none added.
- Logging and the debug override: reverted. `grep -rn -i -E "T26-DEBUG|dbgT0|dbgTimer" components source manifest tools` returns exit 1. canWatchRecordings (ScPlayer.brs:384-386) is the original one-line body. The current file is byte-identical to the pre-debug snapshot, apart from line endings.
- Injection: no new dynamic URLs.
- Platform claims: platforms.yaml was not touched by this pass, and no commit was made, so no `Platform-Ready:` trailer exists.

## Plan coverage
- **With rights + recordings: recordings row only; Up/Down do nothing; Left/Right/OK as before.** MET.
  - Code: the rec branch is at brs:817-828. Up/Down fall to `return true`.
  - Shots 10 and 12 show recordings only, with no tab line.
  - From review-1: 02=03 by sha256, and 04 shows Right moving the highlight.
- **Without rights: the live strip, no tab line, unchanged hint.** MET. Shot 13 (normal build, 21:50:49, after the 21:50:20 revert) shows the strip, "Watching · live" on 3ABN, the hint "Left / Right to switch · OK for the channel page", and no tab line.
- **A late "yes" never swaps under the hand; swaps when the panel next hides.** MET, now including the panel-already-hidden path. Shot 11 shows the strip kept under the hand, shot 12 shows the swap after the hide, and shot 10 shows the yes taking effect at once while the panel was hidden (log runs A and B).
- **Back from a recording returns to that channel live, the recording highlighted.** MET by code reading, as in review-1; not re-run on device (the report says so). The path: onItem resets rowPicked (:126), recKeep (:128), and refreshRecs restores recIndex (:409-411).
- **Contract doc updated; the old entry's tab-line text marked superseded.** MET. The old entry's :45-46 highlight wording (L3) and the channel-switch clause (N1) are LOW follow-ups.
- **Device: debug override, reverted after.** MET. device-log-2.txt has the `[T26-DEBUG]` lines for both runs and no runtime error or crash lines. The only BRIGHTSCRIPT line is the existing compile warning, an unused variable in ScQr.brs:240. The grep above and the snapshot comparison confirm the revert.

## Notes
- **Evidence coverage.** device-log-2.txt was last written at 21:49:54, right after run B's 10.5 s line. It does not cover run B's hide and shot 12 (21:50:08), or the normal-build run of shot 13. Those shots show the app running, so no crash is likely, but the log cannot prove that for that stretch. Next time, let devlog.js run past the last capture.
- **Key order in run B.** It is not stated which keys run B pressed. Four Rights from 3ABN would land on Kids, but shot 11 shows Praise Him. This does not affect the finding, which only needs the strip kept after the 10.5 s yes, and it is kept.
- **Errored-stream edge, not new.** While the stream is errored the panel never hides (brs:244, :248). So a rights holder who pressed a key before a late yes stays on the strip until Back or a channel switch. After a switch, the hide timer starts only at the next key: `showChrome` at :814 runs while `m.errored` is still true, and playUrl clears it at :159. The doc's "never while an error shows" implies this. The old entry's "a viewer with rights always ends on the recordings" (:74) is therefore slightly overstated for errored streams and for channels with no recordings. Not worth a finding.
- **The same scratchpad.** The scratchpad shown in this session holds the dev's `ScPlayer.brs.before-debug`. I read it only to compare hashes.
- bsc-run-2.txt (21:48:40) runs right after the fix edits (21:48:39) and before the debug deploy. It lists 59 files and no diagnostics. I did not re-run bsc (report-only).

Knowledge applied: review-findings-name-instances-the-fix-must-cover-the-class (each review-1 finding tabled by ID; M1 traced through every rowPicked/row write and every refreshRecs caller; L3 checked in both docs it named, which found it PARTLY), a-cited-screenshot-must-show-the-finding-it-is-cited-for (shots 10-13 read at full size and matched to their branch; capture times checked against the fix edit (21:48:39), the pre-debug snapshot (21:48:52) and the revert (21:50:20)), spec-once-x-show-y-rules-can-erase-the-main-case (summary; "kept under the hand" rule traced through the channel-switch path: N1), key-event-fires-on-both-down-and-up-edges (summary; onKeyEvent returns on `not press` before setting rowPicked, :797), mysdatv-live-recordings-and-qr-contract, mysdatv-api-1-5-contract
Knowledge contradicted: none
