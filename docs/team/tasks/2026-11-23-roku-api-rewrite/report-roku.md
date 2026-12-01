# report-roku — T16: Roku mySDAtv on the mysda.itulix.com API

## STATUS
DONE (code), review-5 APPROVE. Built and device-checked: steps 1-4, 6, 10, 11, the
list half of 7 and step 8's 404 path. Built, not provable yet: 7-8 playback with a
real film (none exists: operators must publish one FREE and one PAID film). Steps 5
and 9 settled by Q6: no payment QR; the TV points to apps.mysdatv.com (subscription)
and mysda.itulix.com (films). Step 10 by Q7: the donate QR reads `page_url` from the
API. Step 4 by Q8: logout run on the Roku (`logout <- 200`); **the dev Roku is
signed out and left on Log in** — the owner signs in again. Q9: sign-up card →
apps.mysdatv.com/register/, donate card "Give by card, crypto or Zelle." (device:
codes decoded, `qr-decode-11-12.txt`). Q10 (owner): "Leave main as it is; decide later" - `main` untouched.

### After review-5 (self-checked: ~20 lines, words and one fixed https link)
| ID | Change | Evidence |
|---|---|---|
| Q9 | `ScSiteUrl()` → `https://apps.mysdatv.com/register/` (a constant; the page answers 200); join body "apps.mysdatv.com, then log in here with the same email and password."; give body "Give by card, crypto or Zelle." | Screenshots 11, 12; `qr-decode-11-12.txt` (join → apps register, give → mysda donate) |
| N8 | Signed-in Account body: the status FIRST, then "Logged in as <name, else email>." — a long account can only cut the tail. | `tools/account-text-fit.js`: every status alone ≤ 2 lines; with a 52-char email only the tail passes 2 lines. Not seen on device (needs a signed-in session) |
| — | Log in subtitle "Use the email and password of your mySDAtv account." (was "your mysdatv.com subscription"); ScSignIn.xml header comment. | Screenshot 12 |
Security checklist walked by me for this delta (reviewer.md): no new network call, no
token or user data handled, the only new URL is a fixed https constant on a mySDAtv
host, no new input parsed; nothing to flag.

### Round 1 review fixes (review.md)
| ID | Fix | Evidence |
|---|---|---|
| C1 MED | A record with no `issuer` (old wchupload sign-in) keeps the old wchupload check-purchase, skips `/me`, and is only forgotten on sign-out. `ScAuthIsMysda()` reads the issuer. | Code: ScAuthTask `checkAccess`/`refreshMe`/`signOut`, ScFilmTask `sessionEnded`. Not run on device: making an old-style record needs a wchupload sign-in with real credentials. |
| C2 MED | Order from a registry cache (`mysda/order.<category>`, name + meta, ~2 KB); a kind "order" task after boot refreshes it. Boot never waits on mysda. | `device-log-2.txt`: launch 1 `matched -1` then `order ... cached (24/16/10)`; launch 2 `matched 24 / 15 / 10` before the refresh ran. |
| C3 | `/play` 401/403 with a stored mysda session asks `/me`; refused → session cleared, "Log in" dialog, `publishSession()`. | Code only (no film). |
| C4 | `ScHttp` "not sent" returns `headers: []`. | Code. |
| C5 | `ScClearAuthIfToken(token)` and `ScUpdateAuthCustomer(c, token)` act only on the session that made the request. | Code. |
| C6 | No change: no name-key collision today (24/24, 10/10, 15/16). | Measured. |
| C7 | Unknown task kind does nothing; sign-out is the explicit kind "signOut". | Code. |
| C8 | `checkout()` and `ScPayHostOk` removed (owner's Q6: no payment QR). | review-3: FIXED |
| C9 | ScNet header and ScAuthTask.xml / ScFeedTask.xml / ScFilmTask.xml comments brought up to date. | Code. |
| C10 | No change: no film detail screen in this task (description kept for one). | — |
| C11 | Screenshot 04 retaken with the new Help wording. No signed-out Account shot (signing out ends the owner's session). | `screenshots/04-account-help-dialog.jpg` |
| C12 | An empty film list no longer bumps `filmsVersion`. | `device-log-2.txt`: `0 films`, no Home rebuild. |
| S1 | Posters only from `mysda.itulix.com`. | Code. |
| S2 | No change: the cookie goes only with requests for the playlist the mysda 302 named (and its segments, spec: same `/vod/<asset>/` path). Unproven without a paid film. | — |
| S3 | The owner's email removed from the task-folder text docs. Screenshots 00, 01, 03, 04 still show it on screen: owner's call at commit time. | `grep` of the task folder: no match in .md/.txt. |

### Round 2 and 3 review fixes (review-2.md, review-3.md)
| ID | Fix | Evidence |
|---|---|---|
| N1 | An old-build session's wchupload check-purchase is read exactly as before T16 (yes only for `data:true` or `statusCode 200`). | review-3: FIXED |
| N2 | `/play` refused for an old-build session → "Log in" dialog; the session is kept for catch-up. | review-3: FIXED |
| N3 | Report brought up to date (this table, Verification, Device verification); `device-log-3.txt` (one line: "Console connection is already in use") deleted. | This file |
| N4 | `links.app` and the donate `page_url` are kept only when the WHOLE value matches `^https://([a-z0-9-]+[.])*mysdatv[.]com(/[A-Za-z0-9._/-]*)?$` / `^https://mysda[.]itulix[.]com(/[A-Za-z0-9._/-]*)?$`; else the fixed address. | `tools/url-pattern-test.js`: 15/15 cases, incl. the backslash trap `https://evil.example\.mysdatv.com` (rejected) |
| N5 | Open: the "Scan to sign up" card (owner's 2026-11-19 choice) still points to www.mysdatv.com while the text says apps.mysdatv.com. Goes to the owner as a question. | — |
| N6 | The film `page_url` is kept only if it is a plain `https://mysda.itulix.com/...` address (`ScMysdaUrlOk`, shared in ScData with the donate check; `ScUrlOk` also refuses a line break, since PCRE `$` matches before a final newline). | Code; bsc 0 errors |
| N7 | Open: the donate card's words ("A tax-deductible donation unlocks catch-up for a whole year") now sit beside mysda.itulix.com/donate, which does not mention catch-up. Goes to the owner with N5. | — |
| note | Settings are published as soon as they arrive, and again with the donate link, so a slow `/public/donate` never holds back Help. The scene reads each publish from the event. | `device-log-6.txt`: settings, then `donate <- 200 page_url kept: true`; screenshot 10's give code still decodes to `https://mysda.itulix.com/donate` |
| fit | The signed-out Account text was cut off on the device ("…same email and pass…": the body label holds TWO lines under the two-line heading). Shortened to "… Subscribe at apps.mysdatv.com, then log in here."; the signed-in "no catch-up" line (not reachable on the owner's account) shortened the same way. | Screenshot 10 (fits); `tools/account-text-fit.js` with the app's own SemiBold metrics: the cut text measures 3 lines and a shown 2-line text measures 2 (calibration), both new texts 2 |

## BRANCH
`production-latest` (owner's name, pre-approved), from `design/showcase` 8563c56.
Nothing committed yet, nothing pushed.

## Summary
The Roku app now signs in, checks the subscription, reads the account and signs out
through mysda.itulix.com; orders and names its channels from `/public/channels`;
loads films (row hidden while empty) with free and paid playback; and shows support
contacts from `/public/settings`. Streams, recordings and schedules stay on
wchupload and getdvr.php (the API has none of them yet).

## Endpoint by endpoint

| # | Endpoint | Where | State |
|---|---|---|---|
| 1 | `POST /api/account/login` `{email,password,return_token:true}` | `ScAuthTask.signIn` | **On device: 200**, owner signed in (the owner's account) |
| 2 | `POST /api/account/check-purchase` `{productId:15}` | `ScAuthTask.checkAccess` (mysda sessions; old-build sessions keep the wchupload call) | On device: **500 "Unknown"** for a subscribed account = server fault (owner, Q5); reported, `server-fault-check-purchase-500.md` |
| 3 | `GET /api/account/me` | `ScAuthTask.refreshMe`, at boot (mysda sessions) | On device: 200; name on Account ("Nino") |
| 4 | `POST /api/account/logout` | `ScAuthTask.signOut` (mysda sessions) | Owner Q8 (a). **On device**: `[ScAuthTask] logout <- 200`, `[ScScene] auth signOut ok=true status=200` (`device-log-6.txt`); Account switched to signed out (screenshot 10) |
| 5 | `GET /api/account/checkout?productId=15` | **not used** | Measured: hop 1 carries the session token in its query; hop 2 Stripe ~460 chars. Owner (Q6): no payment QR now; viewers are sent to apps.mysdatv.com. Code removed. |
| 6 | `GET /api/public/channels?category=` | `ScFeedTask` kind "order" (after boot) → registry cache → join at the next boot | On device: TV 24/24, radio 10/10, languages 15/16 matched (from the cache) |
| 7 | `GET /api/public/films` | `ScFilmTask.listFilms`, Home "Films" row | On device: 200, 0 films, no row |
| 8 | `GET /api/films/{slug}/play` | `ScFilmTask.playFilm`, scene `onOpenFilm` | Built; **unproven** with a real film (none exists) |
| 9 | `POST /api/films/{slug}/buy`, `/api/films/pass` | **not used** (owner, Q6) | A not-bought film says "buy it, or get the Movies pass, on mysda.itulix.com/films/<slug>" as text: the films are sold there, not on apps.mysdatv.com |
| 10 | `GET /api/public/donate` | `ScSiteTask` (page_url → `siteSettings.donateUrl`), `ScLinks.ScDonateUrl`, re-armed on Log in and Account when the settings land | Owner Q7 (a). **On device**: `donate <- 200 page_url kept: true`; the "Scan to give" code decodes to `https://mysda.itulix.com/donate` (`qr-decode-09.txt`, screenshot 09). Fallback: the fixed www.mysdatv.com donation page. |
| 11 | `GET /api/public/settings` | `ScSiteTask`: Account → Help (phones, email), Movies pass price, `links.app` for the subscribe text | On device: values kept; Help dialog shows phones + email |

Owner's Q6 (2026-11-23): "Forget about Stripe QR Code right now ... ask them to
navigate to https://apps.mysdatv.com/, or find where to move on with Payment inside
this Website." Measured on that site (tools/apps-site-probe.js,
tools/apps-site-subscribe.js, read-only): log in → open any channel
(`/watch/<id>`, the same ids as the Roku catalogue) → "Purchase Required" → the
**Purchase Access** button opens the payment page. `/profile` can only cancel a
subscription; the site sells no films. The Roku now says so in words:
- the "Catch-up isn't on this account yet" dialog: "Subscribe on apps.mysdatv.com:
  log in with this account, open any channel and choose Purchase Access. Then play
  the recording here again. Or scan the donation code on the Account screen."
- Account, signed out: "... Subscribe at apps.mysdatv.com, then log in here ...";
  signed in without catch-up: "... subscribe at apps.mysdatv.com, or donate ...".
- The address is the operators' `links.app` setting when it is a plain https
  address on a mysdatv.com host, else `https://apps.mysdatv.com/`.
- The sign-up QR card is unchanged (www.mysdatv.com, the owner's 2026-11-19 choice; N5 asks
  about it). The donate card reads the API's page_url since Q7 (step 10).

Not used, by plan: shop, products, people, contact, register/forgot/reset/change
password, POST me, cancel-subscription, purchases, expired, films/return, webhook,
content (legacy). FAQs: **left out** — all 23 are about the mySDAtv box and
INTERLESS (firmware, HDMI), with HTML answers; listed for the owner to overrule.

## Files changed
- `source/ScNet.brs` — header lists every endpoint; `ScMysdaBase()`; `ScHttp`
  returns response headers (also on the not-sent path); `ScFirstLocation`;
  `ScUpdateAuthCustomer(c, token)`; `ScClearAuthIfToken`; `ScAuthIsMysda`;
  `issuer:"mysda"` in the stored record.
- `source/ScData.brs` — `ScHttpsHost` (moved here: ScData is loaded where ScNet is
  not); film item/card/line/price/buy text; `ScHelpText`; `ScAppHostText`,
  `ScSubscribeText`.
- `source/ScGlobals.brs` — `catFilms`, `filmsVersion`, `openFilm`, `siteSettings`.
- `source/ScUi.brs` — card action `film`.
- `components/sc/tasks/ScAuthTask.brs/.xml` — mysda sign-in (logs status + server
  message, never credentials), check-purchase (old sessions: the old call and
  parse), me, logout; unknown kinds do nothing.
- `components/sc/tasks/ScFeedTask.brs/.xml` — kind "order" fills the registry cache
  after boot; the lists join on the cache.
- `components/sc/tasks/ScFilmTask.brs/.xml` (new), `ScSiteTask.brs/.xml` (new).
- `components/sc/ScScene.brs` — `/me` at boot; films, settings and the channel-order
  refresh after boot (not in the boot gate); film open/play with a request
  generation, an "Opening" dialog, login → retry, and resets on screen change,
  player start, deep link and Cancel; subscribe wording.
- `components/sc/ScPlayer.brs` — `film` kind plays in the recording (VOD) mode;
  paid-film cookie as `HttpHeaders`; film info line, no channel badge.
- `components/sc/screens/ScHome.brs` — Films row; featured channel pinned to 3ABN
  (`3abn2_live`) now that mysda's order puts 3ABN Proclaim first.
- `components/sc/screens/ScAccount.brs` — Help button + dialog; subscribe wording.
- `components/sc/screens/ScSignIn.brs` — "too many tries" (429) message.
- Task folder tools: `channel-join-probe.js`, `redirect-auth-listener.js`,
  `apps-site-probe.js`, `apps-site-subscribe.js`, `roku-log.ps1`,
  `roku-log-stream.ps1`, `bsc-check.sh`, `ScProbeTask.brs.txt/.xml.txt` (the
  temporary probe, removed from the app).

## Decisions
- **New sign-in now** (owner Q3/Q4 asked "old or new?"): the mysda token is accepted
  by both hosts, so one sign-in serves all calls. A session saved by the old build
  keeps the old wchupload calls until the viewer signs in again (review C1).
- **check-purchase 401 handling**: only "Unauthenticated"/"Sign in first" ends the
  session, and only the session that asked; any other 401 is a "no". 500 stays
  "couldn't check" (server fault).
- **Channels**: mysda decides order, names and `meta`, from a cache refreshed after
  boot (review C2); wchupload keeps ids, streams, DVR ids and logos (the card
  colours in `ScBrandTable` are keyed by wchupload id). Unmatched wchupload
  channels stay at the end.
- **Featured channel**: pinned to 3ABN by stream id, so Home did not change.
- **Paid playback**: roUrlTransfer follows `/play`'s 302 itself, so "yes" is read
  from the first Location, and the cookie from Set-Cookie; the cookie goes on the
  Video content as `HttpHeaders` (same host for playlist and segments).
- **Payments** (owner, Q6): no QR; words pointing at apps.mysdatv.com for the
  subscription, mysda.itulix.com/films/<slug> for a film.

## Verification
- brighterscript 0.73 on a fresh copy (relative rootDir): **0 errors, 53 files**
  after the Q6 and review-2 changes; the same run with a planted file caught
  **2 of 2** planted errors. Round 1 also found one real bug of mine (a `list()`
  function colliding with a `list` parameter in ScData) — fixed.
  Tool: `tools/bsc-check.sh`.
- Device (Roku 192.168.0.106, LOCK roku): `device-log-1.txt`, `device-log-2.txt` (its line 188, the /play 404, was added by a reader still attached after round 2), `device-log-4.txt`, `device-log-5.txt`, `device-log-6.txt`,
  screenshots below. Every number in the endpoint table's "On device" column is
  from those logs or `probe-log-*-raw.txt`.
- Not verified on device: any real film (the 404 path IS, screenshot 07); the 429 message; the
  subscribe wording in its natural place (it shows only when check-purchase says "no", and the owner's
  subscribed account gets 500); an old-build session (needs a wchupload sign-in).

## Device verification
- `screenshots/00-signin-failed-owner.jpg` — the owner's first try (OLD sign-in).
- `screenshots/01-after-owner-signin.jpg` — NEW sign-in: "You're logged in".
- `screenshots/02-home-hero-3abn.jpg` — Home hero still 3ABN; On now in mysda order.
- `screenshots/03-account-signed-in.jpg` — Account: name from the account, Help.
- `screenshots/04-account-help-dialog.jpg` — Help from `/public/settings`
  ("call A or B, or email C").
- `screenshots/05-channels-operator-order.jpg` — Channels in mysda order and names
  ("Hope Channel"); language filters unchanged.
- `screenshots/06-home-bottom-no-films-row.jpg` — no Films row while empty.
- `screenshots/07-film-play-404-dialog.jpg` — step 8's 404 path on the Roku: a
  made-up PAID film opened through a TEMPORARY deep-link hook (ECP
  `input?contentId=t16-film`, removed after) → `ScFilmTask` → `/play` →
  "This film isn't available". Log: `device-log-2.txt:188`
  `play t16-no-such-film <- 404 location=false cookie=false` (that reader was still
  attached; its file got the line).
- `screenshots/10-account-signed-out-after-logout.jpg` — after the on-device logout:
  signed-out Account with the Q6 wording ("Subscribe at apps.mysdatv.com, then log in
  here."), fitting; give code decodes to `https://mysda.itulix.com/donate`.
- `screenshots/09-account-donate-qr-from-api.jpg` — Account with the donate code
  from the API: decoded `https://mysda.itulix.com/donate` (give) and
  `https://www.mysdatv.com/` (sign up) — `qr-decode-09.txt`; log `device-log-5.txt`.
- `screenshots/08-needsub-dialog-apps-site.jpg` — the Q6 subscribe wording in the
  "Catch-up isn't on this account yet" dialog (opened by the second temporary hook,
  `t16-needsub`, removed after: the owner's subscribed account gets 500, never
  "no"). The text fits the dialog.
- After removing the hooks: a clean build installed and booted
  (`device-log-4.txt`: order 24/15/10 from the cache, settings 5 values incl.
  `links.app`, `/me` 200, check-purchase 500, 0 films).
- Seen, not a regression: Home's hero follows the last focused channel card, so
  after scrolling it can name 3ABN Proclaim above 3ABN's series row (before T16 the
  first card of the rows happened to be 3ABN).

## Learnings candidates
- Roku roUrlTransfer on a cross-host 303: drops `Authorization` and `Cookie`,
  forwards other custom headers (`X-T16`) — refines the KB redirect entry.
- `GetResponseHeadersArray()` returns one AA per header (11 entries for a 1-hop
  chain), not one per response.
- The 8085 console replays recent history on connect, and allows ONE client
  ("Console connection is already in use"); `Add-Content` per chunk loses lines
  while another process reads the file (use one shared FileStream).
- mysda checkout's first hop carries the session token in the URL; apps.mysdatv.com
  opens the same URL in a new tab.
- A Stripe Checkout URL is ~460 chars (66-char session path + 358-char fragment):
  too long for a v10 QR.
- Laravel `email` validation rejects domains without mail (example.com) with 422.
- A registry-cached order, refreshed after boot, keeps a secondary API out of the
  boot gate (launch 1 uncached, launch 2 from the cache, both on device).

## Blockers
None. Roku `main`: left as it is by the owner (Q10), decision later. Follow-ups outside this task: test
films (operators publish one FREE and one PAID film, then steps 7-8 get a device
pass, including the paid-film cookie); the check-purchase 500 server fault
(`server-fault-check-purchase-500.md`, for the API side); the owner signs in on
the dev Roku again.

Knowledge applied: urltransfer-follows-redirects-and-forwards-custom-headers,
negative-response-code-is-a-libcurl-error-not-http-status,
async-gate-needs-generation-and-visible-state,
qr-payload-needs-link-grade-validation, laravel-api-needs-accept-json-header,
bsc-zero-errors-can-mean-zero-files-checked, secondary-feed-must-not-join-the-boot-gate (summary),
mysdatv-public-api-churches-contract (summary), mysdatv-live-recordings-and-qr-contract (summary),
verify-on-device-not-in-the-compiler (summary), on-device-qr-encoder-in-brightscript (summary)
