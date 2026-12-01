# Review 4: 2026-11-23-roku-api-rewrite (T16, round 4)

VERDICT: REQUEST_CHANGES

Reviewed: uncommitted working tree on `production-latest` at HEAD 8563c56.
- `git diff -- source components` sha256: ae5949f3c352cc11a2d9a95a879a1dc95f508788d1e6a0a167de0977c84cb9c0.
- Untracked files: ScFilmTask.brs 4761fd31..., ScFilmTask.xml 90fa9e99..., ScSiteTask.brs 0fd2975a..., ScSiteTask.xml d2411a33....
- Source listing: 18 files (14 modified, now including ScLinks.brs; 4 new).
- The pin matched review-4-pin.txt at the start and again just before writing.
- This round covers the Q7 donate changes, which landed while round 3 was running.

**Why REQUEST_CHANGES with no HIGH or MEDIUM finding:** one plan acceptance item is still unmet, step 4 (logout seen working on the Roku). Under the verdict rules that alone sets the verdict. As agreed, it goes to the owner as a question, together with N5 (the sign-up card); neither is repeated below as a code finding. The verdict becomes APPROVE once logout is run on the device or the owner waives that proof. Knowledge filing is the orchestrator's closing step and is not counted against the diff.

## Earlier findings
| ID | Status | Evidence |
|----|--------|----------|
| N4 LOW | FIXED | `links.app` is now kept only if the whole value matches `^https://([a-z0-9-]+[.])*mysdatv[.]com(/[A-Za-z0-9._/-]*)?$` (ScSiteTask.brs:29-30, `urlOk`).<br>**Tests:** I re-ran `tools/url-pattern-test.js` and got 15/15. My own extra cases with the same pattern in JS:<br>- rejected: `https://apps.mysdatv.com/ call 555` (the free-text case from round 3), a trailing `\n`, `https://.mysdatv.com`, `HTTPS://` in upper case;<br>- accepted: `https://-.mysdatv.com/`, which is still a mysdatv.com host.<br>**PCRE vs JS:** PCRE's `$` also matches before a final newline, which JS's does not. That difference cannot matter here, because the value is `Trim()`med first.<br>**Class check, every operator-settings value that reaches the screen or a QR:**<br>- phone / phoneUS: `^[0-9+() .-]+$`, 7-20 characters (Help).<br>- email: address regex, 6-80 characters (Help).<br>- `movies.pass_price`: `^[0-9]{1,4}([.][0-9]{2})?$` (film buy text).<br>- `links.app`: whole-URL pattern (Account and needSub text).<br>- donate `page_url`: whole-URL pattern `^https://mysda[.]itulix[.]com(/[A-Za-z0-9._/-]*)?$`, ≤100 characters (the "Scan to give" QR).<br>**Single writer:** grep finds exactly one write of `siteSettings` (ScScene.brs:479, from the Task's checked result), so no unchecked value can get in.<br>**Sibling case:** a film's `page_url` comes from `/public/films`, not from settings, and still uses the host cut. It is listed as new LOW N6. |
| N3 LOW | PARTLY | Done: the round-1/2/3 tables are updated (C8 now shows removed; N1-N5 rows added), device-log-3.txt is deleted, and Verification mentions the extra line in device-log-2. Still stale in report-roku.md:<br>- lines 81-82 say "Unchanged: the two QR cards (sign-up → www.mysdatv.com, donate → www.mysdatv.com donation page)", which contradicts endpoint row 10 and Q7;<br>- the Verification list of device logs (line 144) omits device-log-5.txt, though Device verification cites it. |
| N5 | open (owner) | Not reviewed as code, as instructed. Kept under Plan coverage as an open owner item. |
| C6, C10, S2 | NOT | Unchanged LOW items left open by choice (name-key join, no film detail view, cookie in `HttpHeaders`). |
| C11, S3 | PARTLY | Unchanged. Screenshot 09 is one more shot showing the owner's email address on screen (S3). There is still no signed-out Account shot (C11). |

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N7 | LOW | source/ScLinks.brs:32-34 (give card body), with ScLinks.brs:18-25 | **The give card's promise now sits under a different destination.** The card still says "A tax-deductible donation unlocks catch-up for a whole year", but the code now opens `https://mysda.itulix.com/donate`. That page offers a Stripe donate link and an every.org crypto link (live `/public/donate`: `card_url`, `crypto_url`, `page_url`). I fetched both donate pages read-only: each mentions tax-deduction receipts, and neither mentions catch-up. Neither proves the promise holds for every way to give on the new page, especially a crypto gift through a third party. This matters for the KB rule that the words next to a QR must match what it opens ([[qr-payload-needs-link-grade-validation]]). | Ask the owner to confirm that a donation on mysda.itulix.com/donate (card and crypto) unlocks catch-up. If not, reword the body, for example "A tax-deductible gift to the ministry". |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N6 | LOW | source/ScData.brs `ScFilmBuyText` (the `ScHttpsHost(page)` check, then `Mid(page, 9)`); components/sc/tasks/ScFilmTask.brs:81 (`scPage`) | **N4's sibling, for films.** The film's `page_url` (from `/public/films`) is shown as text in the "isn't on this account yet" dialog after only a host-cut check. The host must equal `mysda.itulix.com`, so a browser still lands on mysda; but the path is free text (spaces included), so API data can put arbitrary words into the dialog, such as a phone number to "pay by phone". It is not reachable today (0 films), and the data comes from the operators' own system, so LOW. | Validate `page_url` in `toFilm` with the same whole-URL pattern used for donate (`^https://mysda[.]itulix[.]com(/[A-Za-z0-9._/-]*)?$`), falling back to `/films/<slug>`. Move `urlOk` into ScData so the film task and the site task share it. |

**Security pass over the round-4 changes:**
- **New endpoint:** `GET /public/donate` is sent to the constant https mysda base, with no token.
- **QR payload:** only a whole-pattern-checked mysda URL of 100 characters or fewer reaches the QR. That is well inside what the on-device encoder handles (v10-M holds 213 bytes). Otherwise the code falls back to the fixed www donation page.
- **ScSignIn scope:** ScSignIn does not include ScData. `ScDonateUrl` uses only `m.global` and `type()`, so no out-of-scope call exists ([[source-dir-not-in-component-scope]]).
- **Logging:** the log prints a boolean only.
- **Secrets:** none added, and no `http://` added.
- **Not applicable on Roku:** the manifest, WebView and network-config items.

## Plan coverage
- **Step 1 login:** MET.
- **Step 2 check-purchase:** called. It answers a server-fault 500 (reported), and the app handles it.
- **Step 3 /me:** MET.
- **Step 4 logout: NOT MET.** Not run on the device; it goes to the owner.
- **Steps 5 and 9:** settled by Q6 (words, no QR).
- **Step 6 channels:** MET (device-log-5: 24/15/10).
- **Step 7 films list:** MET for the empty list.
- **Step 8 /play:** the 404 interim proof is MET (screenshot 07).
- **Step 10 donate: MET.** device-log-5 shows `donate <- 200 page_url kept: true`. Screenshot 09, read at full size, shows the give code, now with visibly fewer modules (a shorter URL). qr-decode-09.txt decodes it to `https://mysda.itulix.com/donate`, matching the live API's `page_url`. I did not re-decode it myself.
- **Step 11 settings:** MET.
- **Signed-in viewers stay signed in:** MET by construction.
- **No HIGH open:** MET.
- **Knowledge filed:** pending (orchestrator).
- **Open with the owner:** the logout proof, N5 (the sign-up card), test films, Roku `main`.

## Notes
- **Settings now wait for donate.** ScSiteTask publishes one result after both requests, which run one after the other (15 s timeout each). A slow `/public/donate` therefore holds back the Help phone numbers, `appUrl` and the pass price, which show their fallbacks in the meantime. Publishing the settings first and then the donate URL (a second write to `siteSettings`, which notifies because the value changes) would keep Help as fast as before.
- **Re-arming the QR cards.** When `siteSettings` lands after a screen has already drawn its cards, the give code is cleared and drawn again. That is one encode of about 0.1-0.3 s on the render thread ([[on-device-qr-encoder-in-brightscript]]), and only if Account or Log in was opened before the settings arrived. Acceptable. An unchanged URL does nothing (`ScQrCard.onUrl`).
- **Static check.** The dispatcher reports brighterscript 0.73 at 0 errors on 53 files. I did not re-run it (this review is report-only).

Knowledge applied: qr-payload-needs-link-grade-validation, url-encoding-does-not-block-dot-segment-path-traversal, source-dir-not-in-component-scope, on-device-qr-encoder-in-brightscript (summary), equal-value-field-writes-do-not-notify, review-findings-name-instances-the-fix-must-cover-the-class
Knowledge contradicted: none
