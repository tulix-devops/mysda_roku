# Review: 2026-11-26-live-catchup-only, review 3 (check-purchase `data:false` = NO Catch-up)

VERDICT: APPROVE

Reviewed: components/sc/tasks/ScAuthTask.brs, sha256 85ed1f39e5757cc4c8d1a289c620a758cd654b72ed168c801bd1a4fef0121644 (matches the dispatch pin before the read and again before writing); 50 entries in `git status --porcelain`, both times; pin unchanged. Scope: `checkAccess` / `accessFromAnswer` only (ScAuthTask.brs:83-146), with their helpers and callers.

## Earlier findings (re-review only)
This is a review of a new change (the owner rule "Yes, parse data"), not a fix pass. Review-2's open LOWs (L3, N1) are about the contract docs and are outside this scope. They are not re-tested here.

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| C1 | LOW | docs/team/tasks/2026-11-26-live-catchup-only/tools/edit-access-parse.js:6-41 (find string) | The find string is not the code the report calls "the old checks". It already has `said = LCase(ScStr(json.data))` and the data:false rules (lines 13-14, 20, 22, 30). The report (report-roku.md:135-139) describes the replaced code as `type(json.data) = "roBoolean" and json.data = false/true`. That code is in no task tool. The step that swapped the roBoolean checks for `said` is missing, or the script was rewritten after its first run. So the task folder does not hold a replayable record of the real fix. My equivalence check below is against the find string. The roBoolean version is known only from the report's prose. | Add a line to the report: "edit-access-parse.js was revised in place; the roBoolean block it first replaced was: ...". Or keep both steps as separate scripts. |
| C2 | LOW | components/sc/tasks/ScAuthTask.brs:107 and :121 | The body is now parsed twice: once in `checkAccess` for the log line, once in `accessFromAnswer`. An empty or non-JSON body therefore prints two `BRIGHTSCRIPT: ERROR: ParseJSON` lines per check instead of one. device-log-4.txt:68, :81 and :85 show the line from :145 in the probed build, which is :121 in the shipped file. The report's "pre-existing behaviour" is true per parse but not per check. The cost is console noise only. | Optional: guard the logging parse with `if Len(res.body) > 0`. Or log from `accessFromAnswer` (a print is not a state side effect). |

### Behaviour equivalence (find string vs shipped), every input other than `data:false`
I traced each branch by hand against the replaced block:
- **mysda 2xx (200-299):** old: "yes" unless `said = "false"`. New (:136-138): same. A non-JSON or empty body gives `said = ""`, so "yes" in both. 204 with an empty body gives "yes" in both. `data` as object, null or `{}` gives "yes" in both.
- **wchupload 2xx:** old: non-AA JSON gives "error", `said="false"` gives "no", `said="true"` or `ScStr(statusCode)="200"` gives "yes", anything else "no". New (:130-134): the same tests in the same order, written as early returns.
- **401/403:** old: `isAuthRefusal(msg)` gives "unauthorized" plus `ScClearAuthIfToken`, otherwise "no". New: :140 returns "unauthorized" or "no", and the clear moved to :111. `msg` comes from the same `ScStr(json.message)`, read only for an AA. This branch does not depend on the host in either version.
- **404:** "no" in both (:142-143).
- **Anything else** (1xx, 3xx, 5xx, 0 timeout, -1 not sent): old left the initial `out.access = "error"`. New returns "error" (:145).
- **Session-clear side effect:** in the new code, "unauthorized" comes only from :140, so `if out.access = "unauthorized"` (:111) clears exactly when the old 401/403 refusal branch did. The early `auth = invalid` return (:91-94) still clears nothing, as before. The `ScClearAuthIfToken` token guard is unchanged (source/ScNet.brs:160-163). `accessFromAnswer` itself has no side effects: no registry access, no node writes.
- **Parameter types:** `code as integer` and `body as string` get `GetResponseCode()` / `GetString()`, or the literal `{code:-1/0, body:""}` (source/ScNet.brs:67-73). `isMysda as boolean` gets `ScAuthIsMysda`, which is typed `as boolean` (ScNet.brs:168). None of these can be a type mismatch at the call.
- **`data:false` on both hosts:** `ScStr` (source/ScData.brs:19-22) maps both `roBoolean` and `Boolean` to "true"/"false", and a string passes through, then `LCase`. mysda gives "no" (:137). wchupload gives "no" (:132), checked before the statusCode-200 yes, so `{"statusCode":200,"data":false}` is "no".

### The probe ran the shipped function
- debug-probe-access-on.js calls `accessFromAnswer(...)` by name inside ScAuthTask's own `work()` (a `probeAccess` kind). It does not use a copy.
- The backup it took before patching, `scratchpad/ScAuthTask.brs.before-debug3`, has sha256 85ed1f39..., identical to the pinned file. So the probed build was the shipped code plus the inserted lines.
- Cross-check: the probe inserts 24 lines after `sub work()`. The device's ParseJSON errors cite `ScAuthTask.brs(145)`, and 121 + 24 = 145, the `ParseJson(body)` inside `accessFromAnswer`.
- device-log-4.txt: 38 lines end "true" and 0 end "false" (19 cases x 2 launches). :64 and :128 show `type=Boolean ScStr=false`.
- Reverted: `grep -rn "T26-DEBUG\|probeAccess\|dbgProbe\|dbgT" components source` gives exit 1. ScScene.brs sha256 589af900... equals its `.before-debug3` backup.

### Callers
- The result shape `{ok, reason, status, access, kind}` and the four access words are unchanged (ScAuthTask.brs:90, :110-113; ScAuthTask.xml:18).
- ScScene `onAccessDone` (ScScene.brs:819-845) reads only `res.access` and `res.status`.
- ScAccount.brs:41 and ScPlayer.brs:124 only bump `m.global.checkAccess`.
- Nothing needed to change.

### `"roBoolean"` class grep
- `grep -rn '"roBoolean"' components source`: 2 hits (ScFilmTask.brs:87, ScData.brs:19). Both also test `"Boolean"`.
- Filtering those hits for lines without `"Boolean"` gives exit 1.
- Other single-spelling type checks (roString, Integer and so on) are all paired: ScBuyPopup.brs:142, ScTime.brs:68, ScData.brs:16-18.

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|

None.
- **Secrets:** no key, token or password literal in the changed lines. `Bearer` is built from the stored token (ScAuthTask.brs:69), which is unchanged.
- **Transport:** both hosts are https (ScNet.brs:28, :34), unchanged. No http:// endpoint was added.
- **Logging:** :109 prints the status code and up to 120 characters of the server's `message`. It never prints the token, `data`, or the account. This is unchanged.
- **Injection:** none. The body is only JSON-parsed and compared.
- **Storage:** no new writes. The clear path is unchanged.
- **Dependencies:** none added.
- **WebView, manifest, cleartext config, cert validation:** N/A (BrightScript).
- **Platform claims:** no `Platform-Ready:` trailer is involved (nothing is committed). This change does not touch `platforms.yaml`.

## Plan coverage
- The owner rule (2026-11-26, "Yes, parse data": a check-purchase 2xx whose `data` says false gives NO Catch-up) is **MET** on both hosts. Code: ScAuthTask.brs:132 and :137. Device: device-log-4.txt:65, :72, :73, :75, :78, plus the second launch :129-142.
- Every other input keeps its old answer, and the clear happens exactly as before: **MET** (equivalence above).
- The probe is reverted: **MET** (grep exit 1, backup hashes match).
- plan.md:29 put "the access check itself" out of scope, and ScAuthTask.brs is not in plan.md's Files list. This change widens the scope on the owner's word. It is not a plan criterion, so I record it here and nothing is NOT MET.

## Notes
- **Probe coverage.** The probe did not exercise 403, the "Sign in first" refusal, the 2xx bounds (201, 299, 300), a wchupload empty-body 200 (expected "error"), or a non-object JSON body on mysda 2xx (`[]`, `true`: expected "yes"). Each one follows from the code by inspection and shares a tested branch, so I did not raise a finding.
- **Unchanged, outside the stated rule:**
  - A 2xx whose `data` is `0`, `"0"` or `"no"` still reads as yes on mysda.
  - A wchupload 2xx with `data:0` and no statusCode 200 reads as no.
  - If the server could ever send these, the owner rule would need extending. No measured body shows them yet (S1 still wants real account answers, report-roku.md:157).
- **Pre-existing behaviour, unchanged by this diff, flagged against the portfolio KB.** `new-token-issuer-scope-the-401-ends-session-rule` says a 401 from an access endpoint never ends a session; only `/account/me` does. `checkAccess` still clears the session on a check-purchase 401/403 whose message is "Unauthenticated." or "Sign in first" (:111). The app contract documents this deliberately (mysdatv-api-1-5-contract.md:193-195), the message gate narrows it, and the token guard narrows it further. I am not raising it as a finding here, but the owner should confirm that check-purchase is meant to differ from the /play rule. If not, route it through `/me` as `refreshMe` does.
- **bsc run.** bsc-run-3.txt shows no diagnostics across 59 files. It ran on a scratchpad copy (`bscw4`), and I cannot tie that copy to the pin by hash.

Knowledge applied: missing-aa-key-compared-with-boolean-is-a-type-mismatch, new-token-issuer-scope-the-401-ends-session-rule, review-findings-name-instances-the-fix-must-cover-the-class, long-lived-task-as-rotating-refresh-token-owner (summary; RetainBodyOnError(true) confirmed at ScNet.brs:54, so 401 messages are readable)
Knowledge contradicted: none
