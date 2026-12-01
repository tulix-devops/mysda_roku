# Review: 2026-11-26-live-catchup-only, review 5 (re-review of the review-4 fixes)

VERDICT: APPROVE

On the dispatcher's scale this is **APPROVE WITH FIXES**:
- 0 HIGH. M1 is FIXED, and no rule is NOT MET.
- What remains is LOW: L1 is PARTLY fixed, L4 is still open (accepted as "Not seen"), and there are three new LOW items. None of them blocks.

Reviewed: four files, each matching the dispatch pin:
- components/sc/ScScene.brs, sha256 f1cb61a63aeaa747265580b8e859b7abdba0c07c3d62c984108864b65f653957
- components/sc/tasks/ScAuthTask.brs, sha256 cb2f8be83fcef3d04b6a2954b6beb79d0e62be0f9d1199eb4c92d5ddb565be91
- components/sc/tasks/ScAuthTask.xml, sha256 f01693530947be598da7c2e9f98f2df2a376d99647eff02c97b4b25005532c2c
- docs/team/knowledge/mysdatv-api-1-5-contract.md, sha256 63175209b86342dd50556516baa89c6de375c923825779f6df0f57eed2163552

I took the hashes before reading anything and again before writing. They matched both times, `git status --porcelain` listed 50 entries both times, and HEAD is 8563c56. Pin unchanged.

## Earlier findings (re-review only)
| ID | Status | Evidence |
|----|--------|----------|
| M1 | FIXED | **What changed.** `onAccessDone` now holds the dialog when the check was refused and a recording is pending. It sets `m.waitMe = true` and returns before any dialog opens (ScScene.brs:855-858). The `startMe()` at :843 runs first. `onMeDone` reads the flag and clears it in the same step (:806-807), then picks the dialog from the /me answer:<br>- `signedOut` → "Please log in again" (:809-810)<br>- `ok` → `needSub` (:811-812)<br>- anything else → "Log in again to watch recordings", with nothing cleared (:813-817)<br><br>**Every path I traced:**<br>(a) *Boot /me already in flight when the refusal lands.* `startMe` returns early because `m.meTask <> invalid` (:791). `waitMe` is still set (:856). The boot /me's `onMeDone` serves it, and that /me used the same token. If the boot /me's result is already queued but not yet handled, the same holds: `meTask` is still set, so the second call is dropped and the queued answer serves the flag. The device probe faked exactly this case by setting `m.meTask` to a busy node before the fake access result (tools/debug-probe-wait-me-on.js).<br>(b) *Second tap while waiting.* `onPlayItem` sets the new `pendingPlay` and `waitMe = false` (:877-878). `catchupAccess` is now "no", so a fresh check runs (:882), because `accessTask` was cleared at :837. The first /me's answer is then swallowed by `not waiting` (:808). The new refusal sets the flag again, and a /me either is still in flight and serves it, or starts now. If the first /me has meanwhile cleared the session, the second check either finds no stored session ("unauthorized" → "Please log in again", :864-865), or is refused, and the /me that follows reads no stored session and returns `signedOut` (ScAuthTask.brs:155-157) → "Please log in again". A live tap while waiting goes through `startPlayer` → `pendingPlay = invalid` (:892), so `onMeDone` clears the flag and opens nothing.<br>(c) *Sign-in from the needLogin dialog, then the access re-check.* Pressing Log in calls `onOpenSignIn` and keeps `pendingPlay` (:370-373). `waitMe` is already false (cleared at :807 before the dialog opened). `onAuthDone` → `startAccessCheck` (:482). `onSignInOutcome` waits for that check (:497-500). If the answer is "yes" the recording plays (:859-861). If it is refused again, the flag is set again and the new token's /me decides.<br>(d) *"Not now".* needLogin and needSub both clear `pendingPlay` (:374-375), and `waitMe` is already false.<br>(e) *A /me that never answers.* This cannot happen short of a Task-thread crash. `ScHttp` waits at most 15 s, then returns code 0 (ScNet.brs:66-70), so `refreshMe` always sets `result`. That answer falls into the third branch.<br>(f) *Leaving the page meanwhile.* `onOpenScreen` (:257) and the deep link (:953) clear `pendingPlay`, so `onMeDone` only resets the flag.<br><br>**Stale flag.** A stale `waitMe = true` can never meet a new pending recording. `pendingPlay` is assigned an item only at :877, and the line after it resets the flag.<br><br>**No crash from an unset field.**<br>- `m.waitMe` is initialised to false in `init` (:40). Every write is a boolean (:807, :856, :878).<br>- `res.refused` is always present on a checkAccess result: `out` starts with `refused: false` (ScAuthTask.brs:93), the early return keeps it, and :116 overwrites it with a boolean.<br>- `onAccessDone` only observes tasks of kind "checkAccess" (:826-832).<br>- `res.ok` and `res.reason` are always present on a /me result (ScAuthTask.brs:153).<br><br>**Device check.** device-log-6.txt:122-124 shows round 1 `waitMe=true dialog=invalid` after the access result, then `waitMe=false` after /me. Shots 21, 22 and 23, read at full size, show the three dialog texts, and each text matches its code branch. Shot 24 is the normal build, Home, with no dialog. |
| L1 | PARTLY | **Fixed: the tapped-recording dialog.** A refused old-issuer session gets "Log in again to watch recordings", and nothing is cleared. `refreshMe` returns `{ok:false, reason:""}` at once for a non-mysda record (ScAuthTask.brs:159), and that answer reaches the third branch (ScScene.brs:813-817). The contract now names this case (mysdatv-api-1-5-contract.md:197-200).<br><br>**Not fixed: the Account line.** Review-4 L1 listed the Account line as part of the same impact. It still says "No catch-up on this account yet: subscribe at …" for that session (ScAccount.brs:57), because `catchupAccess = "no"` is set before the wait (ScScene.brs:850). The same holds after a boot check, where no tap happens, so a refused wchupload session is told to subscribe until its 10-day local expiry. Still LOW. Fix in the table below (C1). |
| L2 | FIXED | ScAuthTask.xml:13 documents `(+ refused for checkAccess)`. :18-23 define `refused` and say "unauthorized" only when no session is stored. :19-20 say a 401/403 is "no" and never clears the session. All of this matches the code at ScAuthTask.brs:93-97 and :116. |
| L3 | FIXED | ScAuthTask.brs:86-88: the paragraph ends at "end a session." and "A record from the OLD wchupload sign-in" starts its own line. The edit was comment-only, so code lines are unchanged apart from the shift. |
| L4 | NOT (accepted) | `out.refused` at ScAuthTask.brs:116 still has not run on a device. The probe injected a ready-made result with `refused: true`, and no real refused token was available. report-roku.md says so itself ("L4 noted"). By inspection it is still safe: `res.code` is always an integer, `msg` is always a string, and `isAuthRefusal` is typed. This stays a LOW open item until a real refused token runs check-purchase → /me end to end. |

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| C1 | LOW | components/sc/screens/ScAccount.brs:57; components/sc/ScScene.brs:850 | **(L1 remainder.)** For a session /me cannot judge (old wchupload issuer, or /me gave no answer), the dialog now says "Log in again", but the Account screen still shows "No catch-up on this account yet: subscribe at …". This also applies after a boot check where nothing was tapped. | Have the access-wait decision publish what it learned. For example, set a global `catchupRefused` (true when check-purchase refused the sign-in and /me did not confirm the session with `ok`) in `onAccessDone`/`onMeDone`. ScAccount then says "Log in again to check catch-up" instead of the subscribe text. Clear the flag on publish after a sign-in or sign-out. |
| C2 | LOW | components/sc/ScScene.brs:809; components/sc/tasks/ScAuthTask.brs:173-175 | **"Session ended" can be shown over a session that is still live.** `refreshMe` sets `reason = "signedOut"` after any refused /me, even when `ScClearAuthIfToken` kept the record because a newer sign-in replaced the token meanwhile (ScNet.brs:160-163). `onMeDone` now turns that reason into "Your session has ended" while `publishSession` has just republished the new, still signed-in session. That new token was never judged by /me, because its own `startMe` was dropped by the guard while the old /me was in flight. This is the in-flight shape in session-transitions-must-reach-in-flight-and-loaded-work (ninth instance: ask the session why it ended, do not trust the error caught). It is almost unreachable: an old-token /me (at most 15 s) has to stay in flight across a completed sign-in while a recording is pending. | In `onMeDone`, choose the first branch on `not m.global.viewerSignedIn`, read after `publishSession()`, instead of `res.reason = "signedOut"`. If the viewer is still signed in after a `signedOut` answer, call `startAccessCheck()` again, or fall to the third branch. |
| C3 | LOW | components/sc/ScScene.brs:843-858, :876-882 | **No on-screen feedback during the wait.** After a tap, the viewer waits silently for check-purchase (up to 20 s) and then, when it refuses, for /me (up to 15 s more). The first wait was there before. The M1 fix adds the second. A second tap is handled correctly (path (b)), so this is UX only. Review-4 suggested it as optional. | Optionally show a "Checking…" dialog in the style of the existing `filmWait` while `waitMe` is set, and replace it with the final dialog. Otherwise, accept this and record it. |
| C4 | LOW | components/sc/ScScene.brs:617-633 (onOpenFilm) | **A PAID film opened during the wait can lose its dialog (pre-existing, window wider).** `onOpenFilm`/`askFilm` do not clear `pendingPlay`. A PAID film opened while a recording waits shows "Opening …", and then the late /me answer replaces that dialog spec with needLogin or needSub (`onOpenDialog` overwrites `m.dialog.spec`, :339-347). The same overlap existed with the access answer alone. The /me wait makes the window up to 15 s wider. | Clear `pendingPlay` in `onOpenFilm`, as `startPlayer`, `onOpenScreen` and the deep link already do. A film the viewer has chosen overtakes the waiting recording. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None. The pass for the changed lines:
- **Secrets:** no literals. The Bearer header is still built from the stored token (ScAuthTask.brs:69).
- **Transport:** no new endpoint. Both bases are https (ScNet.brs:27-35).
- **Logging:** no new print in the shipped code. The probe's prints are reverted: `grep -rn "T26-DEBUG|dbgRound|dbgFake|dbgProbe|dbgTimer|probeAccess" components source` exits with 1.
- **Storage and session integrity (owner rule "Only /account/me"):** `grep -rn "ScClearAuth|sec.Delete|\"AUTH\"" components source` finds only two session clears:
  - `ScClearAuthIfToken` in `refreshMe` (ScAuthTask.brs:174), which needs a /me 401, a refusal message and the token guard;
  - `ScClearAuth` in `signOut` (:192).

  The other `sec.Delete` (ScPlayer.brs:775) deletes a resume record, not the session. `checkAccess` and `accessFromAnswer` (:92-147) call neither clear. The new third branch clears nothing. The rule still holds.
- **Injection:** none. The dialog texts are constants.
- **Dependencies:** none.
- **WebView, manifest, cleartext config, cert validation:** N/A (BrightScript).
- **Platform claims:** nothing is committed and there is no `Platform-Ready:` trailer. platforms.yaml is untracked and outside this scope.

## Plan coverage
- **Review-4 M1 (hold the "no" dialog until /me answers): MET.** Every listed path is traced in the table above. Device rounds 1-3 are in device-log-6.txt:122-143, and shots 21, 22 and 23 match their branches.
- **Review-4 L1 (legacy session told to log in, not to subscribe): PARTLY.** The dialog is done. The Account line is C1, LOW.
- **Review-4 L2 and L3: MET.**
- **Review-4 L4: still open.** It is record-keeping and blocks nothing.
- **Owner rule 2026-11-27 (check-purchase never ends a session): still MET.** See the grep under Security.
- **Contract updated: MET.** mysdatv-api-1-5-contract.md:196-200 describes the three outcomes, and they match ScScene.brs:809-817 word for word.
- **Probe reverted, tied to the pin: MET.**
  - `scratchpad/ScScene.brs.before-debug5` hashes to f1cb61a6… (the pin).
  - `scratchpad/dbg5-on.js` is byte-identical to tools/debug-probe-wait-me-on.js.
  - The probe build `bscw10/proj/components/sc/ScScene.brs` differs from the pinned file only in 22 added lines, all tagged T26-DEBUG.
  - The bsc copy behind bsc-run-5.txt (`bscw9/proj`) holds all three source files with the pinned hashes. Its log reports 59 files and no error or warning lines.

## Notes
- **Evidence limits.**
  - Only round 1 proves "no dialog before /me" from the log. Rounds 2 and 3 print the previous round's global value, as the report admits.
  - The fake results arrive synchronously, because a field set on the render thread fires the observers in place. Real Task answers are queued. The code holds in either order (path (a)).
  - No real refused token has run the chain (L4).
- **Expected behaviour, not a finding.** A mysda session whose /me fails on the network gets "mySDAtv didn't accept this sign-in for recordings". That is acceptable, because check-purchase did refuse the sign-in. The contract says "no answer" belongs to that branch.
- **Unchanged from review-4.** The owner decision point raised there still stands: if check-purchase refuses a token that /me accepts, a paying viewer gets needSub with no way out. Under M1 that is now the explicit `ok` branch.

Knowledge applied: session-transitions-must-reach-in-flight-and-loaded-work (C2: in-flight /me across a sign-in; ninth instance's "ask the session why it ended"), missing-aa-key-compared-with-boolean-is-a-type-mismatch (summary; every `= true` read checked for an always-set key/field), review-findings-name-instances-the-fix-must-cover-the-class (L1 tested beyond the dialog; found the Account line), access-endpoint-401-with-buy-links-and-who-clears-the-session (summary; owner rule clear-call grep), new-token-issuer-scope-the-401-ends-session-rule (summary; legacy session offered Log in, not judged), a-cited-screenshot-must-show-the-finding-it-is-cited-for (summary; shots 21-24 read against their branches)
Knowledge contradicted: none
