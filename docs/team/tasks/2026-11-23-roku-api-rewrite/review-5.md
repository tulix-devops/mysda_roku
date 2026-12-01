# Review 5: 2026-11-23-roku-api-rewrite (T16, round 5)

VERDICT: APPROVE

Reviewed: uncommitted working tree on `production-latest` at HEAD 8563c56.
- `git diff -- source components` sha256: 58fe74c4c6841dc6902821dd0d8c29288f59037f4c856ea69b6f17e281411fc4.
- Untracked files: ScFilmTask.brs ab04b6e2..., ScFilmTask.xml 90fa9e99..., ScSiteTask.brs bdbb37d4..., ScSiteTask.xml d2411a33....
- Source listing: 18 files (14 modified, 4 new).
- Pin: unchanged. It matched review-5-pin.txt at the start and again just before writing.

**Why APPROVE:** no finding is HIGH or MEDIUM. Every acceptance item is now met, apart from the items that wait on the owner. Step 4 (logout) has run on the Roku (device-log-6.txt:65-66, screenshot 10).

**Open with the owner, not counted against the code:**
- N5 and N7: where the QR cards point and what they say.
- Test films, for real FREE/PAID playback.
- Roku `main`.

Knowledge filing is the orchestrator's closing step. The LOW items below are for follow-up.

## Earlier findings
| ID | Status | Evidence |
|----|--------|----------|
| N6 LOW | FIXED | **The fix:** `ScUrlOk(v, pattern)` matches the whole value and refuses CR/LF (ScData.brs:381-384), which covers PCRE's `$`-before-newline case. `ScMysdaUrlOk` (ScData.brs:388-390) wraps it.<br>**Film `page_url`:** checked at parse, ≤120 characters, else empty (ScFilmTask.brs:83-84). Checked again where it is shown, falling back to `/films/<slug>` (ScData.brs:370).<br>**ScSiteTask:** uses the shared helpers (lines 30 and 45); its local `urlOk` is gone.<br>**Class check, every API value shown as text or encoded in a QR:**<br>- Settings phone, phoneUS, email, pass price: regex-checked.<br>- `links.app`: whole-URL pattern.<br>- Donate `page_url` (QR): `ScMysdaUrlOk`, ≤100 characters.<br>- Film `page_url` (text): `ScMysdaUrlOk`.<br>- Film title, genre, year, and channel name/meta: plain labels, not links.<br>- Film description: has no reader.<br>- Poster, `hls_url` and the `/play` Location are loaded or played, never shown. Each must be on exactly the `mysda.itulix.com` host; the host check needs an exact match, so a browser-style misparse cannot reroute them.<br>- The server's sign-in `message` is only logged.<br>Nothing left takes API text into a link without a whole-value check. |
| Note (review-4: settings wait for donate) | FIXED | ScSiteTask.brs:36 publishes the settings at once. Line 49 publishes again only when a donate link was kept, so that second write always changes the value and always notifies. The field holds a copy, so changing `out` afterwards cannot alter the first publish.<br>ScScene `onSiteDone(msg)` reads `msg.getData()` and no longer clears `m.siteTask` (the old code would have crashed on the second publish).<br>device-log-6 shows `settings` and then `donate ... kept: true` on both launches, and the give code is redrawn as `https://mysda.itulix.com/donate`.<br>Small comment slip: "kept until its run ends" — in fact `m.siteTask` is never released. It is one idle Task node, harmless. |
| N3 LOW | FIXED | report-roku.md: the stale lines 81-82 about the QR cards are gone. Verification now lists device-log-5 and device-log-6. STATUS matches the state (logout run; the dev Roku is now signed out). |
| C11 LOW | FIXED | Screenshot 10 is the signed-out Account (read at full size): three buttons (Log in / Not now / Help), and the new body text in two lines, not cut off. |
| C6, C10, S2 | NOT | Unchanged LOW items, left open by choice. |
| S3 | PARTLY | Unchanged: screenshots 00, 01, 03, 04 and 09 show the owner's email address. Screenshot 10 does not. This is the owner's call at commit time. |

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N8 | LOW | components/sc/screens/ScAccount.brs:57-58 (body label: ScAccount.xml:31, 860 px wide, 2 lines on the device) | **The signed-in Account text is cut off for longer accounts.** The text fit was checked only with the owner's short name and a 14-character email. I ran the dev's own measurement (`account-text-fit.js`, the app's SemiBold metrics, calibrated so that "3 lines" here means "2 lines plus an ellipsis" on the device) on more realistic accounts:<br>- `Maria (maria.gonzalez1987@gmail.com)`: the no-catch-up text measures 3 lines, so "…or donate below." is lost.<br>- `Christopher Alexander (christopher.alexander@example.com)`: all three status texts measure 3 lines, so the end of each is lost.<br>The cut falls on the part Q6 added: where to subscribe. The needSub dialog still gives the full instruction, and the yes/unknown cut-off predates T16, so LOW ([[text-measurement-and-label-height]]: a short Label loses text silently). | Put the status in its own one-line Label under "Logged in as …", or show only the name when there is one (the email goes on a separate line). Check with a 35-character email in `account-text-fit.js`. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| (none new) | | | | |

**Security pass over the delta:**
- **Requests:** no new requests or headers. The settings and donate calls were already reviewed: constant https mysda base, no token.
- **Logout:** sends the Bearer only to `mysda/account/logout`. device-log-6 shows `logout <- 200`, then `auth signOut ok=true status= 200`, and the token is not in the log.
- **URL checks:** validation is now stricter (CR/LF refused).
- **Secrets:** none, and no `http://`.
- **Not applicable on Roku:** the manifest, WebView and network-config items.

## Plan coverage
- **Steps 1-11 seen working on the Roku: MET, apart from the owner items.**
  - Step 1 login: MET.
  - Step 2 check-purchase: called. The server answers a 500, which is the reported server fault, and the app handles it.
  - Step 3 /me: MET.
  - **Step 4 logout: MET** (device-log-6.txt:65-66; screenshot 10 shows Account signed out).
  - Steps 5 and 9: settled by owner decision Q6.
  - Step 6 channels: MET.
  - Step 7 films list: MET for the empty list.
  - Step 8: the 404 interim proof is MET. Real-film playback waits on the owner's test films.
  - Step 10 donate: MET (Q7, decoded code).
  - Step 11 settings: MET.
- **Signed-in viewers stay signed in across the update:** MET by construction (review-2 C1, review-3 N1).
- **Independent review with no HIGH open:** MET (0 HIGH in all five rounds).
- **Knowledge filed:** the orchestrator's closing step.
- **Owner items:** N5/N7 (the QR cards), test films, Roku `main`.

## Notes
- **The dev Roku is signed out after the logout proof.** The owner has to sign in again before any further device check that needs a session.
- **Static check.** The dispatcher reports brighterscript 0.73 at 0 errors on 53 files. I did not re-run it (this review is report-only). `ScUrlOk` and `ScMysdaUrlOk` live in ScData.brs, which ScFilmTask, ScSiteTask and the scene all include. ScSignIn does not include ScData, but it does not call them.
- **Open LOW findings for follow-up:** C6, C10, S2, S3 (partly), N8.

Knowledge applied: qr-payload-needs-link-grade-validation, review-findings-name-instances-the-fix-must-cover-the-class, equal-value-field-writes-do-not-notify, text-measurement-and-label-height (summary), source-dir-not-in-component-scope
Knowledge contradicted: none
