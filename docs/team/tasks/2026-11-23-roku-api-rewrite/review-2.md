# Review 2: 2026-11-23-roku-api-rewrite (T16, round 2)

VERDICT: REQUEST_CHANGES

Reviewed: uncommitted working tree on `production-latest` at HEAD 8563c56. The `git diff -- source components` sha256 is 2e7c7453c7a65cd5a8fd118caeb794d7a6e4a5ca943a27156e721e1b1e031af1. Untracked: ScFilmTask.brs 4a895c58..., ScFilmTask.xml 90fa9e99..., ScSiteTask.brs 622eeea7..., ScSiteTask.xml 41d5cf88.... That is 17 source files in the listing (13 modified, 4 new). The pin matched review-2-pin.txt both at the start and just before writing.

Why REQUEST_CHANGES with no HIGH finding: the code side is done. Every MED from round 1 is fixed, and every finding still open is a LOW that is deferred on purpose. But two plan acceptance items still have no device evidence: step 4 (logout run on the Roku) and step 8 (the 404 path of `/play` seen on the Roku; the plan names it as the proof while no film exists). Knowledge filing is also still pending. Under the verdict rules an unmet acceptance criterion means REQUEST_CHANGES. If the owner accepts those two device proofs as deferred, the code is ready to APPROVE with only LOW findings open.

## Earlier findings
| ID | Status | Evidence |
|----|--------|----------|
| C1 MED | FIXED | **What changed:** `ScAuthIsMysda()` (ScNet.brs:156-158) reads `issuer`.<br>**Every call that sends the token to mysda:**<br>- `checkAccess` (ScAuthTask.brs:99-106): gated. A legacy record goes to wchupload with the pre-T16 headers (Authorization plus both X-Session-Token values, Content-Type, Accept; the same set as the HEAD code).<br>- `refreshMe` (ScAuthTask.brs:140): gated; returns before any request.<br>- `signOut` (ScAuthTask.brs:168): gated; a legacy record is only forgotten.<br>- `sessionEnded` (ScFilmTask.brs:18): gated.<br>- `playFilm` (ScFilmTask.brs:100): NOT gated. It still sends a legacy token to mysda `/play`, but it can no longer clear that record because `sessionEnded` returns false for legacy. The consequence is N2.<br>- `checkout()` (ScAuthTask.brs:188): not gated, but it has no caller (C8).<br>**Every site that clears the session:** grep finds `ScClearAuth()` only in `signOut`, plus `ScClearAuthIfToken` in checkAccess, refreshMe and playFilm.<br>**Result:** no new path can clear a legacy record except an "Unauthenticated." refusal from wchupload, which also cleared it before T16. The mass sign-out risk is gone by construction. The legacy path has not been run on the device (see Plan coverage). |
| C2 MED | FIXED | **What changed:** the feeds now join against a registry cache (`readOrder`, ScFeedTask.brs:97-108). No mysda call remains in the boot path: a grep of `work()` finds only `readOrder`. `fetchPublic` is called only from `refreshOrder`, in kind "order", started in `finishBoot` (ScScene.brs), not counted in `feedsPending` and not bumping `catVersion`.<br>**device-log-2.txt:** launch 1 shows `matched -1` for all three lists, then `order ... cached (24/16/10)` after boot. Launch 2 shows `matched 24/15/10` before any refresh line. AppLaunchComplete was about 2.2 s in both launches.<br>**Failure behaviour:** a failed or empty refresh keeps the old cache (ScFeedTask.brs:84). Matches [[secondary-feed-must-not-join-the-boot-gate]]. |
| C3 LOW | FIXED | **What changed:** a 401/403 with a stored session now calls `sessionEnded()` (a `/me` call). On a refusal it runs `ScClearAuthIfToken` and returns `signIn` with `signedOut:true` (ScFilmTask.brs:127-137). The scene then calls `publishSession()` and shows `filmLogin` (ScScene `onFilmPlayDone`), and Log in leads back to `askFilm`.<br>**Proof:** code only; no film exists to run it. |
| C4 LOW | FIXED | ScNet.brs:55 now returns `headers: []` on the "not sent" path. The other two paths already return arrays (`GetResponseHeadersArray`, and `[]` on timeout), so `res.headers` is always an array in every `ScHttp` result. |
| C5 LOW | FIXED | **Class check, every place that clears or rewrites the stored session:**<br>- `ScWriteAuth`: only on a successful sign-in, so it writes the new session.<br>- `ScUpdateAuthCustomer(c, token)`: compares tokens first (ScNet.brs:136).<br>- `ScClearAuthIfToken`: used at all three refusal sites (ScAuthTask.brs:119 and 155, ScFilmTask.brs:132).<br>- The unconditional `ScClearAuth()` is left only in `signOut`, where it is intended.<br>**Residual (Notes):** the scene's reaction to a stale `unauthorized` answer. |
| C6 LOW | NOT | Not changed, by the dev's choice. The measurement from round 1 still holds (no collisions today). It stays a LOW finding. The cache now stores names too, so a collision would also survive across launches. |
| C7 LOW | FIXED | ScAuthTask.brs:15-20: explicit `"signOut"`; any other kind returns an error result and makes no call. The only caller that signs out (`onRequestSignOut`) sets `kind = "signOut"`. |
| C8 LOW | NOT | Deferred to the owner's Q6. `checkout()` still has no caller, and its allowlist is unchanged. It stays LOW. |
| C9 LOW | FIXED | Updated: the ScNet.brs header (lines 4-20), ScAuthTask.xml (all five kinds plus `busy`), ScAuthTask.brs:85-90 (now says the legacy token was never measured), and ScFeedTask.xml and ScFilmTask.xml. The report has stale lines of its own: see N3. |
| C10 LOW | NOT | Deferred: no film detail screen, and `description` is still parsed with no reader. It stays LOW and needs the owner's OK. |
| C11 LOW | PARTLY | Screenshot 04 was retaken; read at full size, it shows "call 618-... or 877-... (toll-free in the US), or email support@...". That matches what `ScHelpText` builds now. Still missing: a shot of the signed-out Account with three buttons (the dev says signing out would end the owner's session). |
| C12 LOW | FIXED | `onFilmsDone` (ScScene.brs) returns before writing `catFilms` or bumping `filmsVersion` when the list is invalid or empty. device-log-2 shows `0 films` twice. A grep shows `filmsVersion` is written nowhere else. |
| S1 LOW | FIXED | ScFilmTask.brs:73: a poster is used only when `ScHttpsHost(poster) = "mysda.itulix.com"`. Class check: every image URL taken from mysda data. Channel logos from mysda are no longer used at all (`joinPublic` copies only the name and meta), settings carry no images, and film posters are covered. |
| S2 LOW | NOT | Deferred until a paid film exists. The cookie still travels as `HttpHeaders`, which are not limited by host. It stays LOW. |
| S3 LOW | PARTLY | `grep -rlI "@tulix"` over the task folder finds nothing in the .md and .txt files. Screenshots 00, 01, 03 and 04 still show the address on screen; the dev leaves that to the owner at commit time. |

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N1 | LOW | components/sc/tasks/ScAuthTask.brs:112-115 | **The legacy wchupload check-purchase response is read differently.** The fix comment says the old call is "unchanged on the wire". That is true of the request, but the response is now read with mysda's rule ("any 2xx = yes"). The pre-T16 code took a 200 as "yes" only if `data` was true or `statusCode` was 200, and otherwise as "no" (HEAD ScAuthTask.brs). If wchupload ever answers HTTP 200 with an envelope that says no (the shape the old code guarded against), a legacy session now unlocks catch-up. The gate is client-side only (getdvr.php is open), so the impact is small. | For the non-mysda path, keep the pre-T16 reading of a 200: yes only on `data = true` or `statusCode = 200`, otherwise "no". |
| N2 | LOW | components/sc/tasks/ScFilmTask.brs:98-137 | **A legacy session gets "buy" for a paid film.** `/play` is sent the legacy token (not gated), and a 403 then yields `buy`, because `sessionEnded` returns false for a non-mysda record. If mysda refuses legacy tokens, a viewer who owns the film is told to buy it, with nothing to suggest logging in again (a duplicate purchase risk). Legacy records expire within 10 days of their last sign-in (`expiry` is never extended), so this window is short, and no film exists today. | For a non-mysda record, map a `/play` 401/403 to `signIn` without clearing: "Log in again to watch films". The new sign-in writes a mysda record, so this also migrates the viewer. |
| N3 | LOW | report-roku.md, "Verification" and "Device verification" | The report contradicts the fixes. The bullet for 04 still says "(wording since improved)", but the shot was retaken. "Not verified: a mysda outage falling back to wchupload order (code path only)" no longer describes the design: there is no mysda call at boot now, launch 1 with no cache proved the fallback (`matched -1`), and what is unverified is a failed refresh keeping the old cache. The "Files changed" entry for ScNet lacks `ScClearAuthIfToken` and `ScAuthIsMysda`. | Update those three spots. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| (none new) | | | | |

Security pass over the round-2 changes:
- **Token targets:** the token is still sent only to the constant https bases: mysda, and now wchupload again for legacy records. wchupload was the pre-T16 target for that call, and the request is identical.
- **`sessionEnded`:** sends the Bearer only to `ScMysdaBase()/account/me`, and only for mysda records.
- **Channel-order cache:** stores operator names and meta only (no URLs, no tokens) in registry section `mysda`. They are untrusted text, used as labels only.
- **Logging:** the new lines log counts and status codes only.
- **Secrets:** a grep of the diff finds none, and no `http://`.
- **Not applicable on Roku:** the Android manifest, WebView and network_security_config items.

## Plan coverage
- **Steps 1-11 seen working on the Roku with screenshots: NOT MET.** Steps 5, 9 and 10 are excluded on the dispatcher's instruction.
  - **1 login:** MET (device-log-1, screenshot 01).
  - **2 check-purchase:** called; it answers a server-fault 500 (reported), and the app handles that as "error".
  - **3 /me:** MET (device-log-2 `me <- 200`, screenshot 03).
  - **4 logout:** NOT MET. Built but never run on the device. It needs the owner to sign in again afterwards.
  - **6 channels:** MET. device-log-2 shows the cache join at 24/15/10, and screenshot 05 shows the order.
  - **7 films list:** MET for the empty case (`0 films`, screenshot 06).
  - **8 /play:** NOT MET. The 404 path the plan names as the interim proof has been checked only from the workstation, not on the Roku. A temporary debug call to `/films/<nonexistent>/play`, with its log line, would satisfy it.
  - **11 settings:** MET (4 values kept, retaken screenshot 04). The FAQs were left out; the owner needs to confirm.
- **Signed-in viewers stay signed in across the update:** MET by construction, not exercised on the device (C1). A legacy record reaches only the pre-T16 wchupload call, and no mysda refusal can clear it. Suggested proof: a debug build writes the current record without `issuer`, launches, and checks the log for `checkAccess` reaching wchupload, no `me` line, and the session still present.
- **Independent review with no HIGH finding open:** MET (0 HIGH, both rounds).
- **Knowledge filed (LOCK kb):** NOT MET yet (orchestrator step).

## Notes
- **Residual of C5** (narrow, not a finding): if a sign-out and a new sign-in land while the old session's check-purchase is in flight, `ScClearAuthIfToken` correctly keeps the new session. But `onAccessDone` still applies the stale answer: it sets `catchupAccess`, and if a recording is pending it can raise "Your session has ended". A generation on the access check, matching the film flow, would close it.
- **Order changes once after the update:** on the first launch after the update the channel order is still wchupload's, and the mysda order appears from the second launch onwards. This is expected with the cache design. Mention it to the owner, since it could look like a bug in a store review.
- **Logos:** channel logos from mysda are no longer used at all; the round-1 fallback for a channel with no wchupload logo was removed. Every catalogue channel has a logo today, so nothing visible changed.
- **Static check:** brighterscript 0.73, 0 errors on 53 files, as reported by the dispatcher. I did not re-run it (report-only). The new helpers live in ScNet.brs, which every Task that calls them includes.

Knowledge applied: review-findings-name-instances-the-fix-must-cover-the-class, secondary-feed-must-not-join-the-boot-gate, session-transitions-must-reach-in-flight-and-loaded-work, urltransfer-follows-redirects-and-forwards-custom-headers, async-gate-needs-generation-and-visible-state, equal-value-field-writes-do-not-notify, a-cited-screenshot-must-show-the-finding-it-is-cited-for (summary)
Knowledge contradicted: none
