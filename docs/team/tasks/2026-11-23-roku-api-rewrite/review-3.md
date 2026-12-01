# Review 3: 2026-11-23-roku-api-rewrite (T16, round 3)

VERDICT: REQUEST_CHANGES

Reviewed: uncommitted working tree on `production-latest` at HEAD 8563c56. Pin details:
- `git diff -- source components` sha256: cf710f006858e0479b7fda3c3052264f114a6a5f41f2ed03d3701d706547a8e9.
- Untracked files: ScFilmTask.brs 4761fd31..., ScFilmTask.xml 90fa9e99..., ScSiteTask.brs 4bb7dbe8..., ScSiteTask.xml 38191920....
- The source listing has 17 files: 13 modified and 4 new.
- The pin matched review-3-pin.txt at the start and again just before writing.

Why REQUEST_CHANGES: no finding blocks. All three findings from round 2 are fixed in code, and every open finding is LOW. The one plan acceptance item still unmet is **step 4 (logout seen working on the Roku)**. Under the verdict rules that alone holds the verdict. This becomes APPROVE once logout is run on the device, or once the owner waives that proof (the dispatcher says it goes to the owner as a question). Knowledge filing is the orchestrator's closing step and is not held against the diff.

Leftover-hook check: `grep -rn -i "t16-film\|t16-needsub\|TEMPORARY\|ScProbe" source components manifest` finds no matches (exit 1). The only "T16" strings left are comments in three XML headers. In the ScScene diff, the deep-link code only adds `dropFilm()`; nothing remains that handles `contentId` for films.

## Earlier findings
| ID | Status | Evidence |
|----|--------|----------|
| N1 LOW | FIXED | ScAuthTask.brs `checkAccess` now handles a 2xx with a legacy (non-mysda) record using the pre-T16 rule: not JSON → "error"; `data = true` or `statusCode` "200" → "yes"; anything else → "no". I compared this against HEAD's `checkAccess` and the outcomes match for every 200 body. The 401/403 handling for a legacy record clears the session only on an auth refusal ("Unauthenticated", "sign in"). HEAD cleared on every 401/403 except "cannot access" and "not purchased", so the new code never clears more than the old one did. |
| N2 LOW | FIXED | ScFilmTask.brs `playFilm`: a 401/403 with a non-mysda record now returns `signIn` without clearing anything. The scene then shows `filmLogin`, Log in goes to the sign-in screen, and the new sign-in writes a mysda record, so the loop ends after one round. I checked every 401/403 branch: no auth → signIn; legacy → signIn with the session kept; mysda session refused by `/me` → session cleared, signIn; otherwise → buy. |
| N3 LOW | PARTLY | Fixed: the three spots I named (the 04 bullet, the outage line, ScNet under "Files changed"). New stale text in report-roku.md: (a) the round-1 table still says C8 "No change yet: `checkout()` waits on Q6 (its allowlist will be set then)", but the code is removed; (b) STATUS has no N1-N3 fix rows; (c) "Verification" names only device-log-1 and device-log-2, while the shots and the clean boot cite device-log-4; (d) device-log-3.txt is a one-line file that nothing references. Also: device-log-2.txt gained line 188 after round 2. The report says so, but the file is no longer the one round 2 read. |
| C6 LOW | NOT | Unchanged by choice: names are still matched by an ASCII-only key, and no collisions exist today. Stays LOW. |
| C8 LOW | FIXED | The `checkout()` kind, `ScPayHostOk` and the call are gone: grep finds `checkout` only in the ScAuthTask.xml note that explains why. `ScFirstLocation` stays, used only by `/play`. |
| C10 LOW | NOT | Still no film detail view, and `description` is still parsed with no reader. Stays LOW (needs the owner's OK). |
| C11 LOW | PARTLY | Screenshots 04, 07 and 08 match the current code (read at full size). Still no shot of the signed-out Account, and its body text changed again in this round ("Subscribe at apps.mysdatv.com, then log in here..."). |
| S2 LOW | NOT | Unchanged: the paid-film cookie is sent as `HttpHeaders`, which are not limited to one host, and this is unproven until a paid film exists. Stays LOW. |
| S3 LOW | PARTLY | The text docs are still clean. Screenshots 00, 01, 03 and 04 show the owner's email address, which is the owner's call. 07 and 08 do not show it. |

Class test of the Q6 wording: every place on screen that tells a viewer where to subscribe (grep for `subscri`, `mysdatv.com`, `ScSubscribeText`, `ScAppHostText`):
- needSub dialog (ScScene.brs:617): apps site, shown on the device in 08, and the text fits.
- Account signed in, access "no" (ScAccount.brs:52): apps site.
- Account signed out (ScAccount.brs:58): apps site.
- Both needLogin dialogs (ScScene.brs:619, 633): they ask for a log-in only and name no site.
- ScSignIn lede: "your mysdatv.com subscription". Neutral wording.
- Film not bought (`ScFilmBuyText`): mysda.itulix.com/films/<slug>. That matches the measurement that the apps site sells no films.
- **One holdout:** the sign-up QR card on Account and Sign-in, captioned "Create an account & subscribe" and pointing at www.mysdatv.com (see N5).

## Correctness findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N5 | LOW | source/ScLinks.brs:8-22 (shown on ScAccount and ScSignIn) | **Two places to subscribe on one screen.** On Account, the body text now says "Subscribe at apps.mysdatv.com", while the QR card beside it says "Create an account & subscribe" and points at www.mysdatv.com. The card was the owner's 2026-11-19 choice and was left unchanged on purpose. I fetched the www home page read-only: it has a "MySDAtv App" menu link to apps.mysdatv.com, so a viewer can get there in one more step. But the screen now names two different places for the same action. | Ask the owner. Either retitle the card "Create an account" (keeping www) so it no longer claims to subscribe, or point the sign-up QR at apps.mysdatv.com to match Q6. |

## Security findings
| # | Severity | File:line | Finding | Suggested fix |
|---|----------|-----------|---------|---------------|
| N4 | LOW | components/sc/tasks/ScSiteTask.brs:27-29; source/ScData.brs:381-388 | **The `links.app` check is looser than a browser would read it.** `ScHttpsHost` cuts the host only at `/ ? #`, so a value like `https://evil.example\.mysdatv.com` passes. Its host string ends in `.mysdatv.com`, but a browser reads `\` as `/`, so a viewer who types the address shown lands on `evil.example`. This is the backslash case in [[qr-payload-needs-link-grade-validation]]. The host part also accepts spaces and other characters, so up to about 60 characters of free text from an operator setting can land in the Account and needSub sentences. The source is the operators' own console, and the value is shown as text only, so LOW. | Accept only the whole URL shape, for example `^https://([a-z0-9-]+\.)*mysdatv\.com(/[A-Za-z0-9._/-]*)?$`. Otherwise fall back to the fixed `https://apps.mysdatv.com/`. |

Security pass over the round-3 changes:
- **Payments:** the Stripe checkout call that put the token in a URL is gone, along with its allowlist, so the token-in-URL risk is now zero. No QR is drawn from payment data.
- **Token targets:** the token is still sent only to the constant https bases: mysda, and wchupload for legacy check-purchase.
- **`links.app`:** shown as text only, never encoded into a QR and never fetched (see N4).
- **New tools:** `apps-site-probe.js` and `apps-site-subscribe.js` make read-only GETs of public pages and JS chunks, with no credentials, no POSTs and no sign-in.
- **Secrets:** none added, and no `http://`.
- **Logging:** the settings log prints a count only.
- **Not applicable on Roku:** the Android manifest, WebView and network-config items.

## Plan coverage
- **Steps 1-11 seen working on the Roku:**
  - 1 login: MET.
  - 2 check-purchase: called; the server answers 500 (reported), and the app handles it.
  - 3 /me: MET (device-log-4 `me <- 200`).
  - **4 logout: NOT MET.** Not run on the device; it goes to the owner.
  - **5 checkout and 9 buy/pass:** settled by owner decision Q6. Viewers get words, not a QR; neither endpoint is called. Shown on the device in 08 for the subscription.
  - 6 channels: MET (device-log-4: 24/15/10 from the cache).
  - 7 films list: MET for the empty list.
  - 8 /play: MET for the interim proof the plan names. Screenshot 07 shows "This film isn't available", and device-log-2.txt:188 shows `play t16-no-such-film <- 404`. A real FREE or PAID film is still unproven; that waits on test films.
  - 10 donate: pending the owner; excluded.
  - 11 settings: MET (device-log-4 `kept 5 values`, screenshot 04).
- **Signed-in viewers stay signed in across the update:** MET by construction (review-2 C1, and N1 now preserves the old reading too). Not exercised on the device.
- **Independent review with no HIGH finding open:** MET (0 HIGH in all three rounds).
- **Knowledge filed:** pending, as the orchestrator's last step.

## Notes
- **Account text timing.** Account builds its subscribe text with `ScAppHostText()` when it draws, and does not observe `siteSettings`. If Account draws before the settings arrive, it shows the fixed `apps.mysdatv.com`. That equals today's `links.app`, so nothing visible changes; it would only matter if operators changed the setting.
- **Cache refresh race.** In device-log-4, launch 2, the `lang` feed finished after `order languages cached`, so a feed read and the order refresh overlapped. Each registry key is written in one go, so the feed reads either the old order or the new one, both valid. Not a defect.
- **Wording for legacy sessions.** With a legacy session, the film log-in dialog says "Log in with your mySDAtv account" to a viewer the app already shows as logged in. A word like "again" would read better.
- **Static check.** The dispatcher reports brighterscript 0.73 at 0 errors on 53 files, with 2 of 2 planted errors caught. I did not re-run it (this review is report-only). `ScAppHostText` and `ScSubscribeText` live in ScData.brs, which the scene and ScAccount include.

Knowledge applied: review-findings-name-instances-the-fix-must-cover-the-class, qr-payload-needs-link-grade-validation, session-transitions-must-reach-in-flight-and-loaded-work, async-gate-needs-generation-and-visible-state, a-cited-screenshot-must-show-the-finding-it-is-cited-for (summary)
Knowledge contradicted: none
