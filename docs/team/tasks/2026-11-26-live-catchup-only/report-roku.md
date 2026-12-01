# Report · roku · live player shows only Catch-up to viewers with rights

## STATUS
IMPLEMENTED, device-verified on the dev Roku (192.168.0.106) with a temporary debug
override of the access answer (no subscribed account can be typed in: never type
passwords). The override is reverted: `grep -rn T26-DEBUG components source` returns
nothing (exit 1), and the normal build is back on the Roku (shots 07-09).

## BRANCH
None created. Working tree on production-latest, uncommitted (the branch question for
solo/2026-11-25-mysda-api-1-5 is still open with the owner). Nothing pushed.

## Summary
- Viewers with Catch-up rights whose channel has recordings: the live player panel is
  the playing channel's recordings ONLY. The tab line `RECORDINGS  LIVE CHANNELS`, the
  Up/Down swap and the live-channels row are gone for them.
- Without rights, or no recordings yet: the live-channels strip as before (its hint lost
  the " · Up for recordings" suffix, which only showed with recordings).
- Late answer: `refreshRecs` still leaves the row alone once the viewer pressed a key
  (`m.rowPicked`); new in `hideChrome`: when the panel hides on a live player that is
  showing the strip while recordings exist, the row becomes recordings, so the next
  reveal shows them.

## Files changed
- components/sc/ScPlayer.brs: tab setup removed from init; `drawTabs` removed;
  `drawRows` draws one row; Up/Down branch removed from onKeyEvent; hints; `hideChrome`
  late swap; comments.
- components/sc/ScPlayer.xml: the `tabs` group (tabRec, tabLive, tabBar) removed; comment.
- docs/team/knowledge/mysdatv-api-1-5-contract.md: section "Live player: Catch-up rights
  show that channel's Catch-up" rewritten for recordings-only, late-answer rule, layout.
- docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md: new "SUPERSEDED
  2026-11-26" note over the tab-line text.
- Task folder tools/: edit-player.js (the exact code edit), edit-contract.js,
  edit-old-entry.js, debug-override-on.js (the reverted debug patch), devlog.js.

## Decisions
- Late rights while the viewer uses the strip: swap at the next panel hide, not under the
  hand (keeps review-L3 of 2026-11-19), and not "never" (the owner wants rights holders
  to end on recordings).
- A rights holder on a channel with no recordings still gets the live strip (and can
  switch channel there); recordings that arrive later follow the same late rule.
- No heading replaces the tab line: the owner asked for no tab line; the hint names the row.

## Verification
- Static: bsc-check 0 errors, 59 files (bsc-run.txt); plant run catches 2 of 2
  (bsc-plant-run.txt); `node tools/check-scope.js`: scope check clean.
- Grep for leftovers: `grep -rn -i "tabRec|tabLive|tabBar|drawTabs|\"tabs\"|Up for
  recordings|Down for live" components source` -> nothing (exit 1).
- Device, debug build (rights = yes 10 s after the player first asks, timer bumps
  onSession at 10.5 s; device-log-1.txt has the "[T26-DEBUG] rights asked at" lines):
  - 01 no rights yet: live strip, hint "Left / Right to switch · OK for the channel page".
  - 02 rights, panel revealed by Down: recordings only (3ABN), hint "Left / Right to
    choose · OK to watch this recording", no tab line.
  - 03 Up, Down, Down: identical capture (47,393 bytes both) - no swap.
  - 04 Right x2: highlight moves to the third recording.
  - 05 late rights: keys at 2, 5, 8 and ~11.5 s; rights at 10.5 s; at 13 s the strip is
    still there with Praise Him highlighted ("OK to watch 3ABN Praise Him").
  - 06 after the panel hid, Down reveals: recordings only.
- Device, normal build: 07 signed out -> live strip, no tab line; 08 Up -> identical
  capture (41,999 bytes) ; 09 Back -> Home.
- device-log-1.txt: 0 lines matching error/crash.
- Screenshot integrity tool: JPEG captures are not checked by it (0 PNGs); every capture
  was read.

## Not verified
- A real subscribed account (S1 still open; the 2026-11-19 and these captures used a
  debug override).
- OK on a recording and Back-to-live with rights: unchanged code, but not re-run here
  (the debug override does not open the scene's catch-up gate).

## Learnings candidates
- A "late answer must not swap under the hand" rule needs a deferred landing point once
  the alternative row is removed: the panel's auto-hide is a natural one.

## Blockers
None. Commit waits on the branch answer.

Knowledge applied: mysdatv-live-recordings-and-qr-contract, mysdatv-api-1-5-contract,
verify-on-device-not-in-the-compiler (summary)

## Review-1 fixes (review-1.md: APPROVE WITH FIXES, 0 HIGH, 1 MEDIUM, 4 LOW)
Exact edits: tools/edit-review-1-fixes.js.
- M1 FIXED. `hideChrome` (live mode) now clears `m.rowPicked` every time the panel hides,
  then swaps to recordings if they exist. Device, debug build again (device-log-2.txt):
  - 10 run A: Right at 2 s, panel hides with no rights at ~7 s, rights at 10.5 s while
    hidden, Down at 13.1 s -> recordings only (before the fix this case showed the strip).
  - 11 run B (regression of 05): keys at 2, 5, 8, ~11.5 s; at 12.9 s the strip is kept
    under the hand (Praise Him highlighted).
  - 12 after the panel hid -> recordings only.
  - 13 normal build after the revert: live strip, no tab line.
- L1 FIXED. ScPlayer.xml header comment: recordings ONLY, no tab line.
- L2 FIXED. Old entry's SUPERSEDED note now carries the changed late-answer rule.
- L3 FIXED (doc). Back highlights the recording opened from the row; after Next Roku
  still highlights the first one opened (ScScene onCloseOverlay uses item.scProg).
  Code unchanged (pre-existing behaviour, out of scope).
- L4 FIXED (doc). The panel's hide rule: 5 s after the last key, never while an error
  shows, first key on a hidden panel only reveals it; answer while hidden applies at once.
- Static after fixes: bsc-run-2.txt 0 errors, 59 files; scope check clean. Debug
  override reverted again: `grep -rn "T26-DEBUG|dbgT0|dbgTimer" components source` exit 1.
- device-log-2.txt: 0 lines matching runtime error/crash.

## Review-2 (review-2.md: APPROVE; 0 HIGH, 0 MEDIUM)
- M1, L1, L2, L4 FIXED; L3 PARTLY -> now FIXED: the old entry's 2026-11-26 note corrects
  its "just watched" wording (tools/edit-review-2-fixes.js).
- N1 (LOW, doc) FIXED: the contract says an OK on another channel counts as the hand on
  the row, so the live row stays until the panel next hides.
- The old entry's "always ends on the recordings" now names the stream-error exception.
- Doc-only edits after review-2; no code changed after it.
- Run B keys (shots 11-12): Right at 2 s, Right at 5 s, Left at 8 s, Right at ~11.5 s,
  then Down at ~21 s. device-log-2.txt stops at 21:49:54 (before shot 12 and the normal
  build run).

## Back after Next highlights the FIRST recording opened (owner B, 2026-11-26)
Owner: "B) The first one opened, as Roku's code does (contract text changes)". No code
change. Contract line reworded: Back (or the end) returns to live with the FIRST recording
opened from the row highlighted, even after Next played newer ones.
- Code: playNext changes only `m.prog` (ScPlayer.brs playNext); the player's `item` keeps
  A's `scProg`; ScScene onCloseOverlay builds the live item with `live.scRec =
  item.scProg.scRec` (A); onItem sets `m.recKeep`, refreshRecs highlights it.
- Device (debug override 2: rights = yes and the scene's catch-up gate let through,
  tools/debug-override-2-on.js; reverted, `grep -rn T26-DEBUG components source` exit 1,
  ScPlayer.brs sha256 back to a1904065..., normal build re-installed, shot 18):
  - 14 A = "Tiny Tots Worship" (5:45 PM) highlighted in the row.
  - 15 A playing, NEXT EPISODE card "3ABN Today" (6:00 PM) focused.
  - 16 after OK on Next: B "3ABN Today" playing (next card now "Asi Conventions").
  - 17 Back: live 3ABN, row highlight on "Tiny Tots Worship" (A), not "3ABN Today" (B).
- Seen on the way (device-log-3.txt, debug prints since removed): tonight the Roku
  delivered key events, timers and schedule results in bursts and 3ABN's getdvr result
  took 12-40 s, so first opens showed the live row until it arrived; behaviour followed
  the late-answer rule each time (key -> held; panel hid -> recordings). Not a code issue
  found here; the live stream itself stayed on "Loading..." the whole time.

## check-purchase data:false = NO Catch-up (owner "Yes, parse data", 2026-11-26)
Found: the rule was NOT working on Roku before this fix, on either host.
- The old checks were `type(json.data) = "roBoolean" and json.data = false/true`. On this
  Roku `ParseJson("{""data"":false}")` gives type **`Boolean`** (device-log-4.txt:
  "ParseJson false type=Boolean"), so those checks never matched:
  - mysda path: a 2xx with data:false was read as YES (the "defensive" no was dead code);
  - old wchupload path: yes on statusCode 200 regardless of data (data:false -> YES).
- Fix (tools/edit-access-parse.js): the answer is decided in a new side-effect-free
  `accessFromAnswer(code, body, isMysda)` (ScAuthTask.brs); `checkAccess` keeps the HTTP
  call and the only side effect (clear the session on "unauthorized"). `data` is read
  with `LCase(ScStr(json.data))`, which gives "true"/"false" for Boolean, roBoolean and a
  string alike. data "false" -> no on both hosts (wchupload: before the statusCode rule).
  Everything else is unchanged: mysda 2xx otherwise yes; 401/403 -> unauthorized if the
  message is a sign-in refusal else no; 404 -> no; anything else -> error.
- Device proof: a temporary probe (tools/debug-probe-access-on.js; reverted, grep
  T26-DEBUG/probeAccess exit 1) ran the REAL `accessFromAnswer` on 19 sample answers at
  boot: all 19 matched the expected value, on both launches (38 lines "... true", 0
  "... false" in device-log-4.txt). Cases: data false/true/"false"/object, {}, empty 200
  and 204, statusCode 200 with data false/true, statusCode 400, non-JSON, 401 "No access"
  vs "Unauthenticated.", 404, 500.
- The `BRIGHTSCRIPT: ERROR: ParseJSON: Data is empty` console lines for empty bodies are
  pre-existing behaviour (the old code parsed the same bodies); harmless.
- Static: bsc 0 errors, 59 files (bsc-run-3.txt); scope check clean. Normal build
  re-installed (shot 19). No real account answer seen (S1 still wants real bodies).

### Review-3 (review-3.md: APPROVE; 0 HIGH, 0 MEDIUM, 2 LOW)
- C1 (LOW) answered here: the fix was made in two steps and tools/edit-access-parse.js
  records only the second (moving the logic into accessFromAnswer). The ORIGINAL block,
  before any of this task's changes (ScAuthTask.brs:110-123 as read on 2026-11-26):
  ```
      if res.code >= 200 and res.code < 300 and not ScAuthIsMysda(auth)
          ' The old wchupload call, read exactly as before T16 (review N1):
          ' yes only for data:true or statusCode 200.
          if type(json) <> "roAssociativeArray"
              out.access = "error"
          else if (type(json.data) = "roBoolean" and json.data = true) or ScStr(json.statusCode) = "200"
              out.access = "yes"
          else
              out.access = "no"
          end if
      else if res.code >= 200 and res.code < 300
          out.access = "yes"
          ' Defensive: a 2xx that says data:false in so many words is a no.
          if type(json) = "roAssociativeArray" and type(json.data) = "roBoolean" and json.data = false then out.access = "no"
      else if res.code = 401 or res.code = 403
          (unchanged: unauthorized + ScClearAuthIfToken on a sign-in refusal, else no;
           404 -> no; anything else stays "error")
  ```
  The first step (an inline edit) replaced the two roBoolean tests with
  `said = LCase(ScStr(json.data))` and put `said = "false"` ahead of the statusCode rule.
- C2 (LOW) not changed: an empty or non-JSON body now prints two "ParseJSON" console
  errors per check (the log line and accessFromAnswer each parse). Console noise only;
  left as is so the reviewed and device-probed file stays the shipped one.
- Owner question carried from review-3 notes: check-purchase answering 401/403 with a
  sign-in refusal still clears the session (pre-existing, documented in the contract);
  the portfolio rule says only /account/me should end a session. Keep the exception?
- Also noted: a 2xx with data 0 / "0" / "no" still reads as yes on mysda; no real body
  has shown such values (S1 still open).

## check-purchase never ends the session (owner "Only /account/me", 2026-11-27)
- Change (tools/edit-access-no-session-clear.js, plus `refused: false` in checkAccess's
  initial result): `accessFromAnswer` returns "no" for ANY 401/403, "Unauthenticated."
  included; `checkAccess` no longer calls `ScClearAuthIfToken`; it sets `refused = true`
  when a 401/403 message is a sign-in refusal, and ScScene `onAccessDone` then calls
  `startMe()` (GET /account/me), the only call that clears a session (refreshMe, 401 +
  refusal), as /play already does. `refused` starts false so `res.refused = true` never
  compares a missing key (crash; knowledge missing-aa-key-compared-with-boolean...).
  The only "unauthorized" left is checkAccess's no-stored-session early return.
- Device (temporary probe, tools/debug-probe-session-on.js on top of
  debug-probe-access-on.js; reverted: grep T26-DEBUG/probeAccess/dbgFake exit 1, both
  files' sha256 match the pre-probe hashes; normal build re-installed, shot 20):
  - real accessFromAnswer on 20 samples, two launches: 40 lines "true", 0 "false"
    (device-log-5.txt), incl. 401 "Unauthenticated." -> no, 403 "Sign in first" -> no.
  - fake result {access no, status 401, refused true} into onAccessDone: "startMe
    called", catchupAccess = no, no crash.
  - fake result {access unauthorized, refused false}: no startMe, catchupAccess "".
- Static: bsc 0 errors, 59 files (bsc-run-4.txt); scope check clean.
- Contract: mysdatv-api-1-5-contract.md "Who has Catch-up rights" now says 401/403 never
  ends the session; a refusal makes the app ask /account/me.
- Not seen: a real refused token end to end (needs a real account).

### Review-4 (review-4.md: APPROVE WITH FIXES; 0 HIGH, 1 MEDIUM, 4 LOW) and fixes
Exact edits: tools/edit-review-4-fixes.js (step 2 at its end: `m.waitMe = false` in
ScScene init, so the first read never compares an unset field).
- M1 FIXED. A refused check for a tapped recording no longer opens "Catch-up isn't on this
  account yet" at once: onAccessDone sets `m.waitMe` and returns; onMeDone opens
  - /me signedOut -> "Please log in again" / "Your session has ended. Log in to keep
    watching recordings." [Log in | Not now]
  - /me ok -> "Catch-up isn't on this account yet" (needSub, as before)
  - anything else (old wchupload session, which /me never checks, or no answer) ->
    "Log in again to watch recordings" / "mySDAtv didn't accept this sign-in for
    recordings. Log in again to keep watching." [Log in | Not now]; nothing cleared.
  onPlayItem resets `m.waitMe` for a new tap.
- L1 FIXED by the third branch above, and the contract now says what those sessions get.
- L2 FIXED: ScAuthTask.xml documents `refused` and when "unauthorized" occurs.
- L3 FIXED: the merged comment paragraph is split again.
- L4 noted: `out.refused`'s expression ran on no device (no real refused token); the
  chain after it is proven with fakes below.
- Device (temporary probe tools/debug-probe-wait-me-on.js; reverted: all four files'
  sha256 match the pre-probe hashes, grep T26-DEBUG/dbgRound exit 1; normal build
  re-installed, shot 24 Home with no dialog). Three rounds, each a fake refused access
  result for a pending recording, then a fake /me answer:
  - round 1: after the access result `waitMe=true dialog=invalid` (nothing shown before
    /me); /me signedOut -> shot 21 "Please log in again".
  - round 2: /me ok -> shot 22 "Catch-up isn't on this account yet".
  - round 3: /me neither -> shot 23 "Log in again to watch recordings".
  (Rounds 2-3 print the previous round's dialog value: the global field keeps its last
  value, so only round 1 proves "nothing before /me" by the log; the code path is the
  same.) device-log-6.txt.
- Static: bsc 0 errors, 59 files (bsc-run-5.txt); scope check clean.

### Review-5 (review-5.md: APPROVE; 0 HIGH, 0 MEDIUM)
- M1 FIXED on every traced path (boot /me in flight, second tap, sign-in then re-check,
  Not now, /me timeout -> code 0 -> "log in again"); L2, L3 FIXED; L1 PARTLY; L4 accepted.
- Left as LOW follow-ups (not changed, so the shipped files stay the reviewed ones):
  - C1 / rest of L1: the Account screen still says "No catch-up on this account yet:
    subscribe ..." for an old-wchupload session whose check was refused.
  - C2: refreshMe reports "signedOut" even when its token guard kept a NEWER session;
    onMeDone would then say "Your session has ended" while signed in (needs an old-token
    /me in flight across a completed sign-in; almost unreachable). Fix: branch on
    `not m.global.viewerSignedIn` after publishSession.
  - C3: up to 20 s + 15 s with nothing on screen after a tap while both checks run.
  - C4 (older, window now wider): onOpenFilm does not clear pendingPlay, so a late /me
    answer can replace a PAID film's "Opening ..." dialog.

## QA package (owner 2026-11-28: "generate pkg file for me I want to share it to QA")
- Signed .pkg NOT made: it needs the Roku packager's signing-key password (genkey), which
  is not in .env and is not typed. Built the sideload zip instead, as for World Changers.
- Normal production build (`tools/deploy.ps1 -PackageOnly`): 112 entries, manifest at the
  root, version 3.5.00010, no `sc_fixture_base` line; grep T26-DEBUG / probe names in
  components+source exit 1; all 112 entries byte-identical to the working tree (sha256
  per entry). Source: production-latest 8563c56 + the uncommitted working tree (owner:
  "Not yet" on committing).
- Files (out/ is git-ignored):
  - D:\Roku\mysdatv\out\share\mySDAtv-Roku-QA-3.5.00010-20261128-SIDELOAD-THIS.zip,
    490,413 bytes, sha256 cf8aceb3e7c5d7b4d42e2ca3e901827e980df3d293756ac1d8bc171930bef095
  - folder D:\Roku\mysdatv\out\share\mySDAtv-Roku-QA-3.5.00010-20261128\ (the same zip +
    QA-INSTALL.md, 5,822 bytes)
  - bundle D:\Roku\mysdatv\out\share\mySDAtv-Roku-QA-3.5.00010-20261128.zip, 479,361
    bytes, sha256 2a13fd85dd7f47c8573b4a2b636ad0ee52d20e01bccd6e29f1fc6e732f58065c
    (forward-slash entry names)
- Device, THIS file (tools/install-zip.ps1: deletes the dev channel, then installs the
  shared zip unchanged): Install Success; /query/apps lists dev "mySDAtv" 3.5.10 (Roku
  Express, 16.0.4). Shots 25 Home, 26 menu (Home, Channels, Radio, Catch-up, Movies &
  Series, Churches, Account), 27 Movies & Series (2 movies, 0 series today), 28 Test Movie
  signed out -> popup with the Movies pass QR $10/month + Log in / Not now (/play 401),
  29 Free Movie Test plays (media-player state play, 60000 ms). device-log-7-qa-zip.txt:
  0 errors (one compile warning, unused variable in ScQr.brs).
