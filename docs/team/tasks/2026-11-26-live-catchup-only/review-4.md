# Review: 2026-11-26-live-catchup-only, review 4 (check-purchase never ends the session)

VERDICT: APPROVE

On the dispatcher's scale this is APPROVE WITH FIXES. There is no HIGH finding and no rule is NOT MET. M1 should be fixed before release.

Reviewed: components/sc/tasks/ScAuthTask.brs sha256 39f11f4dd2a18b4133063d0f124e5bd4d8bdac2dd68ebdf9fbdb5319c24049db; components/sc/ScScene.brs sha256 ea8e40a8a55a377aefcd300191c77a908242e08ed098f00793070da1e1d9db4a; docs/team/knowledge/mysdatv-api-1-5-contract.md sha256 ff4bda92d74c988e34ef8e212e0ac97a40c0de47b43fb55626d87330acb213f1. All three match the dispatch pin before the read and again before writing. `git status --porcelain` listed 50 entries both times. HEAD is 8563c56. Pin unchanged. Scope: the owner rule "Only /account/me" (2026-11-27) only. That covers `checkAccess`, `accessFromAnswer`, `onAccessDone` and the contract bullet.

## Earlier findings (re-review only)
This reviews a new owner rule, not a fix pass. I did not re-test review-3's C1 and C2. Both are LOW record-keeping and log-noise items, and this edit does not touch them. C2 (body parsed twice) is still present at ScAuthTask.brs:109 and :126.

One review-3 Note is resolved. The pre-existing clear of the session on a check-purchase 401/403 was flagged against the KB, and the owner has now ruled on it. This change implements that ruling.

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| M1 | MED | components/sc/ScScene.brs:827 and :840-841 | **A subscriber whose session ended is told to subscribe.** The viewer taps a recording and check-purchase refuses with "Unauthenticated." or "Sign in first". `onAccessDone` then does two things in the same pass: it calls `startMe()` (:827), and because `access = "no"` it opens `needSub` ("Catch-up isn't on this account yet", subscribe text and QR hint, [Account / Not now]) (:840-841). Moments later /me answers with a refusal. `refreshMe` clears the session (ScAuthTask.brs:172-174) and `onMeDone` republishes it (:802). The viewer is now signed out, but the subscribe dialog stays up. Nothing closes or replaces it. The sign-in refusal is exactly the case where the session is most likely dead rather than unpaid, so a paying viewer with an expired token is sent to buy again. The correct message ("Please log in again", :843) is never shown. Before this change, this path cleared the session and showed "Please log in again". This is the "seventh instance" shape in session-transitions-must-reach-in-flight-and-loaded-work: an action whose session ended on the way must report "session ended", not "failed/no". | When `res.refused = true` and `m.pendingPlay <> invalid`, do not open `needSub` yet. Set a flag, for example `m.accessAwaitsMe = true`, and decide in `onMeDone`: if `res.reason = "signedOut"`, open the existing "Please log in again" `needLogin` dialog. Otherwise (/me 200, error, or a legacy session) open `needSub`. Only `onMeDone` clears the flag. If `startMe` returned early because the boot /me is still in flight, that /me's `onMeDone` serves the flag, so the guard still works. Optionally show the existing "Checking…" style wait in between. |
| L1 | LOW | components/sc/tasks/ScAuthTask.brs:158; docs/team/knowledge/mysdatv-api-1-5-contract.md:195-196 | **A legacy (wchupload, no `issuer`) session is never re-judged.** `refreshMe` returns at once for a non-mysda session (:158). So a refused legacy token now gives catch-up "no", the "Catch-up isn't on this account yet" dialog, and an Account line saying "No catch-up on this account yet: subscribe at …". This lasts until the record's local 10-day expiry (ScNet.brs:102-103, :127). The previous code cleared it and said "log in again". The contract sentence "On a sign-in refusal the app asks GET /api/account/me" does not hold for these sessions, because the request is a no-op. Impact is bounded by the 10-day expiry, hence LOW. | Following new-token-issuer-scope-the-401-ends-session-rule ("an older session is never judged by the new host and is offered Log in instead"): for `refused = true` on a non-mysda session, show "Please log in again" instead of the subscribe dialog, and do not clear anything. This fits the M1 fix, since `onMeDone` sees `reason = ""` and `ok = false` from the early return. Add one line to the contract bullet for legacy sessions. |
| L2 | LOW | components/sc/tasks/ScAuthTask.xml:13, :18 | The interface doc still says `result: { kind, ok, reason, status, access }` and lists `"unauthorized"` without saying when it occurs. The new `refused` key and the fact that "unauthorized" now means only "no stored session" are not documented. | Change the doc to `result: { kind, ok, reason, status, access, refused }`, with `refused (checkAccess): true when a 401/403 message is a sign-in refusal; the scene then asks /me` and `"unauthorized" = no stored session (nothing was sent)`. |
| L3 | LOW | components/sc/tasks/ScAuthTask.brs:87 | The find/replace added its new sentence in front of the original line's continuation. The result is one long comment line that merges two unrelated paragraphs ("…the one call that may end a session. A record from the OLD wchupload sign-in (no issuer) keeps the"). This is cosmetic. | Break the line after "end a session." |
| L4 | LOW | components/sc/tasks/ScAuthTask.brs:115 | The `out.refused` expression ran on no device. The probe called the real `accessFromAnswer`, and fed hand-made results into the real `onAccessDone`, with `refused` hardcoded. Nothing ever ran `checkAccess`'s own derivation, `(res.code = 401 or 403) and isAuthRefusal(msg)`. By inspection it is safe: `res.code` is always an integer (ScNet.brs:67-73), `msg` is always a string (`ScStr`), and `isAuthRefusal` is typed `as string`/`as boolean`. The real chain check-purchase 401 → /me 401 → clear was also not seen, because the device had no stored session (no `[ScAuthTask] me <-` line follows "startMe called" at device-log-5.txt:175). The report says this itself ("Not seen", report-roku.md:212). | Keep the "Not seen" item open until a real refused token runs end to end. Next time, a probe line can call `checkAccess`'s expression on (401, "Unauthenticated."), (401, "No access") and (403, "Sign in first"). |

### What I verified (the dispatcher's checks)

**1. No path from check-purchase clears the session.**
- `grep -rn "ScClearAuth\|RegDelete\|ScWriteAuth\|isAuthRefusal" components source` finds the AUTH registry delete in two places only:
  - `ScClearAuthIfToken` from `refreshMe` (ScAuthTask.brs:173, kind "me");
  - `ScClearAuth` from `signOut` (:191, kind "signOut").
- Every `authData` write or delete lives in source/ScNet.brs: ScWriteAuth :137, ScUpdateAuthCustomer :153, ScClearAuth :174. No other file uses `"AUTH"`.
- `checkAccess` (:91-118) and `accessFromAnswer` (:125-146) call none of these. `accessFromAnswer` can no longer return "unauthorized". 401 and 403 both give "no" (:140-141), whatever the message.
- `onAccessDone`'s "unauthorized" branch (:828-830) calls `publishSession()`. That only reads the registry (ScScene.brs:421-435).
- So check-purchase reaches a clear only through `startMe` → kind "me" → `refreshMe`. The clear there needs both a /me 401 and a refusal message, plus the token guard (ScNet.brs:160-163).

**2. A refusal leads to /me at most once, with no loop.**
- `startMe` is guarded by `m.meTask <> invalid` (ScScene.brs:790), and `onMeDone` clears it (:800).
- Boot: `finishBoot` starts both checks (:126-127).
  - If the boot /me is still in flight when the refusal lands, the guard drops the second call, and the boot /me's answer (same token) decides.
  - If the boot /me has already finished, exactly one more /me runs. That makes two at most per boot.
- Nothing re-triggers check-purchase from a session change:
  - `checkAccess` is bumped only by ScAccount `onActive` when access is "" (ScAccount.brs:41), by ScPlayer init when access is "" or "error" (ScPlayer.brs:124), by `onPlayItem`, by `accessError` "Try again", and after a sign-in.
  - `sessionVersion` observers (ScAccount `draw`, ScPlayer `onSession`) only redraw.
  - After a refusal, catch-up is "no", or "" with signed-out state once /me clears it. Neither re-arms a check.
- So the cycle check → refused → /me → publish → check cannot form.

**3. Every `res.refused` read is safe.**
- There is one read: ScScene.brs:827, `if res.refused = true`.
- `onAccessDone` observes only tasks created in `startAccessCheck` (:810-817), and those always have kind "checkAccess".
- `checkAccess` sets `refused: false` in its initial `out` (:92). That covers the `auth = invalid` early return (:94-97) too. The normal path overwrites it with a boolean expression (:115).
- The `work()` unknown-kind result (:17) has no `refused`, but it can never reach `onAccessDone`.
- No `invalid = true` comparison is possible (missing-aa-key-compared-with-boolean-is-a-type-mismatch).

**4. The remaining "unauthorized" branches.**
- They are reachable only through `checkAccess`'s `ScReadAuth() = invalid` return (:94-97).
- In practice that means `viewerSignedIn` is still true while the stored record has gone or expired (ScNet.brs:96-104). Two cases:
  - The app ran past the 10-day expiry.
  - /me cleared the record and the check started before `onMeDone` republished.
- The behaviour is sensible:
  - `refused` is false, so there is no pointless /me.
  - `publishSession` signs the UI out and empties catch-up (:829-830).
  - A pending recording gets "Please log in again / Your session has ended" (:842-843). For this path that is true, because the stored session really is gone.
- `onPlayItem` itself never starts a check when signed out (:856-857), so the branch cannot show up for a viewer who was never signed in.
- On device, fake 2 (device-log-5.txt:177-179) shows no startMe and catch-up "".

**5. The probe exercised the shipped code and is reverted.**
- The pre-probe backups `scratchpad/ScAuthTask.brs.before-debug3` and `ScScene.brs.before-debug3` hash to 39f11f4d… and ea8e40a8…, the pinned files.
- The scratchpad `dbg3-on.js` and `dbg4-on.js` are byte-identical to `tools/debug-probe-access-on.js` and `tools/debug-probe-session-on.js` (`diff` is empty).
- The device's ParseJSON errors cite `ScAuthTask.brs(151)`. That is pinned line 126 (`ParseJson(body)` in `accessFromAnswer`) plus the 25 lines the probe inserts after `sub work()`.
- device-log-5.txt:
  - 2 × 20 probe lines, all ending `true`, none ending `false`;
  - 401 "Unauthenticated." → no (:87, :152), 403 "Sign in first" → no (:88, :153);
  - fake 1 → "startMe called", catch-up "no", no runtime error (:173-176).
  - The first launch exited at 6.9 s, before the 8 s timer, so the fakes ran in the second launch only.
- Revert: `grep -rn "T26-DEBUG\|probeAccess\|dbgFake\|dbgProbe\|dbgTimer" components source` gives exit 1.
- The bsc copy is tied to the pin: `scratchpad/bscw6/proj/` holds both files with the pinned hashes. bsc-run-4.txt reports 59 files and no diagnostics. Review-3 could not tie its bsc copy to the pin; this run can.

**6. Edit script vs file.** Every replacement in tools/edit-access-no-session-clear.js is present in the pinned file:
- the comment block at :83-87 and :120-124;
- `out.refused` at :115;
- the 401/403 → "no" at :140-141;
- the reduced parse at :126-128;
- the ScScene hunk at :825-827.

Step 2 (`refused: false`, :92) is present as noted. `msg` is no longer used in `accessFromAnswer`, and its declaration was removed with it.

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None. The full pass for the changed lines:
- **Secrets:** no key, token or password literal. The Bearer is still built from the stored token (ScAuthTask.brs:69).
- **Transport:** no new endpoint. The mysda and wchupload bases are unchanged and https.
- **Logging:** :111 prints the HTTP code and at most 120 characters of the server's `message`. No token, account or `data` is printed. `refused` is not logged. Optionally add it to the ScScene line at :824 for device diagnosis.
- **Storage:** the change removes a registry write path (the check-purchase clear) and adds none.
- **Session integrity:** the clear that remains (/me) keeps the token guard, so a sign-in that lands meanwhile survives.
- **Injection:** none. The body is only JSON-parsed and compared.
- **Dependencies:** none.
- **WebView, manifest, cleartext config, cert validation:** N/A (BrightScript).
- **Platform claims:** nothing is committed and no `Platform-Ready:` trailer exists. This change does not touch `platforms.yaml`.

## Plan coverage
- Owner rule (2026-11-27, "Only /account/me"): a check-purchase 401/403 refusal, "Unauthenticated." included, does not clear the session. **MET.** Evidence: the code at ScAuthTask.brs:112-117 and :140-141, the grep in check 1, and device-log-5.txt:87, :88, :152, :153.
- It means only "no Catch-up". **MET.** catch-up becomes "no" (ScScene.brs:832; device-log-5.txt:176). M1 is about what the viewer is told meanwhile, not about the access state.
- Only GET /account/me may end a session, as for /play. **MET.** The only clear calls are `refreshMe` and the viewer's own sign-out. A refusal reaches /me exactly as `onFilmPlayDone` does (:675).
- Contract updated. **MET.** See mysdatv-api-1-5-contract.md:192-196. The legacy-session gap is in L1.
- Probe reverted. **MET.** See check 5.
- The access check is outside plan.md's original scope (plan.md:29). This change widens the scope on the owner's word, as review-3 recorded.

## Notes
- **Owner decision to surface with M1.** Under the rule, a mysda account whose check-purchase says "Unauthenticated." while /me answers 200 keeps its session and gets "no Catch-up". If check-purchase ever refuses a token that /me accepts (a server bug, or a token scope difference), a paying viewer sees the subscribe prompt with no way out except signing out and back in. That follows from the owner's rule and is not a finding. It is worth one line to the owner, because no real account has been measured on either endpoint yet (report-roku.md:212).
- **Pre-existing, out of scope.** `onAuthDone` → `startAccessCheck` after a sign-in is dropped by the guard if an earlier session's check is still in flight (ScScene.brs:811). That old check's answer is then written as the new session's `catchupAccess`. With this change a stale `refused` also triggers a /me. That /me uses the new token and its guard, so it is harmless. The stale access answer itself is the pre-existing issue (session-transitions-must-reach-in-flight-and-loaded-work).
- **Benign race.** The boot /me can sign out first and a late refusal arrive after it. `onAccessDone` then sets `catchupAccess = "no"` while signed out. Every reader also tests `viewerSignedIn` (ScPlayer.brs:385, ScAccount.brs:47, ScScene.brs:854-857), and the /me that follows republishes and empties it. No visible effect.

Knowledge applied: missing-aa-key-compared-with-boolean-is-a-type-mismatch, access-endpoint-401-with-buy-links-and-who-clears-the-session, new-token-issuer-scope-the-401-ends-session-rule, session-transitions-must-reach-in-flight-and-loaded-work, review-findings-name-instances-the-fix-must-cover-the-class (the clear-call class was grepped across components and source, not just the quoted line), test-must-fail-with-its-fix-mutated-out (summary; it informed L4, where the derivation the fakes bypassed was never run)
Knowledge contradicted: none
