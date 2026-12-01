# mySDAtv API docs check (T15, 2026-11-23)

Read-only check. I read https://mysda.itulix.com/docs and its spec
(`/api/public/openapi.json`), then called every public GET endpoint it documents
with no sign-in and no credentials. I compared the results with:
- `docs/team/tasks/2026-11-19-public-api-churches/api-contract.md` (the 2026-11-19
  contract, "the contract" below)
- `docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md`

No code was changed, nothing was committed and nothing was pushed.

## Bottom line

**Nothing the apps call today has changed.** Churches, the wchupload catalogue,
sign-in, check-purchase and getdvr.php behave the same way and return the same
data shape as on 2026-11-19. No current code in any app needs a change.

**The documentation itself has grown a lot.** It is now spec version 1.1.0.
- **New:** paid films, the Movies pass, website accounts and a shop.
- **Changed:** the shape of one endpoint, Films. It now has `access` and
  `price_cents`, and `hls_url` is set for free films only. Films is still empty
  (`total: 0`), and no app has built it yet. Section 4 of the contract is out of
  date, and this matters only when a Films row is built.
- **Removed:** nothing.

## What the docs page is now

On 2026-11-19 the docs page showed 4 endpoints (churches, content, films and
contact). The spec held 6 more GETs that the page did not show (contract §6).
Today `/docs` is a Swagger UI that draws the whole spec: 31 operations on 30
paths, `info.version` = **1.1.0**. The 11-19 version number was not recorded, and
no copy of the 11-19 spec was kept. This run keeps one for next time:
`evidence/openapi-2026-11-23.json`, with sha256
`32641b35732aaccb75430b9228be7ed31e4199b10f4f9e3ca3bb681cde5bf607`.

New rules stated at the top of the spec:
- `/api/public/*` needs no key. CORS is open to any origin (measured:
  `access-control-allow-origin: *`), and GET answers are cached for 60 s
  (measured: `public, max-age=60`).
- The account, film and shop endpoints send **no CORS headers**. Measured on
  `GET /api/account/me`: 401 `{"message":"Sign in first"}`, with no
  `access-control-*` header.
- The paging rules are now written down: `per_page` is one of 12, 24, 50 or 100
  (default 50), and "a page past the end returns the last page". These are the
  quirks we measured on 11-19, now documented. The behaviour is the same.
- "Fields can be added over time, so ignore fields you don't know."
- The spec says what is **not** in this API yet: live stream addresses, the full
  programme guide, a viewer's list of bought films or pass status, and order
  status. So the catalogue and getdvr.php stay where they are.

## Per endpoint

| Endpoint | Verdict | Detail (measured today unless marked "spec") |
|---|---|---|
| `GET /api/public/churches?page&per_page&state` | **Unchanged** | Same keys: `churches[]{name,state,city,description,youtube_url,image_url}`, `states[]{state,churches}`, `paging{page,per_page,total,pages}`. 237 churches, 42 states, California 36. A page past the end repeats the last page (page=8 → page 5, 37 rows). `per_page=7` → 50. State matching ignores case. `state=Nowhere` → `total 0, pages 1, []`. `states[]` comes in every response. Every `image_url` and `description` is null. 3 names hold a phone number. Links: 236 youtube.com and 1 facebook.com. New but harmless: `page=0` and `page=abc` → page 1. |
| `GET /api/public/content` | **Changed (status only)** | Spec: "Kept for older clients. Use the paged endpoints above instead." Still answers 200, no-cache, about 25 KB, with top-level keys `channels, products, people, faqs, settings`. `settings` gained `shop.us_shipping` ("20.00") and `movies.pass_price` ("10.00"). The keys are **flat dotted strings**, `settings["links.donate"]`, not a nested `settings.links.donate`. The contract's notation `settings.links = {…}` reads as nested; the contract's own §6 writes `links.*`, so this is probably how it always was. No app reads this endpoint: the QR links stayed fixed (Q3 b). |
| `GET /api/public/films?page&per_page` | **Changed (shape)** | Spec Film: `slug, title, description, year, genre, poster_url, duration_s,` **`access` (FREE\|PAID)**, **`price_cents`** (null when free or pass-only), `hls_url` (**now nullable: FREE films only**), `page_url`. The contract had `hls_url` always set and no access field. Today: `{"films":[],"paging":{"page":1,"per_page":100,"total":0,"pages":1}}`, still empty. Spec: lists only films that are published, processed and marked "Show in apps", in the order operators set. |
| `GET /api/films/{slug}/play` | **New** | Free film → 302 to `/vod/<asset>/index.m3u8`. PAID film → 302 plus the cookie `mysda_vod_<asset>`: 6 h, `Path=/vod/<asset>/`, HttpOnly, SameSite=Lax. The playlist and its segments answer 404 without that cookie. 403 = no access, 404 = unknown slug (measured: 404 for a made-up slug). This is also the "can this viewer watch it" check. |
| `POST /api/films/{slug}/buy`, `POST /api/films/pass`, `GET /api/films/return` | **New** (spec only, not called) | Buy one film, or start the monthly Movies pass ($10 by default). Each answers 303 and puts Stripe's page in `Location`: read it, don't follow it, and on a TV show it as a QR code. `return` is for the website only. |
| `GET /api/public/donate` | **Unchanged** (now on the docs page) | `{"card_url":"https://donate.stripe.com/00wcMXfDa4FLbuybG37ok00","crypto_url":"https://www.every.org/mysdatv?donateTo=mysdatv#/donate/crypto","page_url":"https://mysda.itulix.com/donate"}`. The spec now says "read the links from here instead of building them in" and "show them as QR codes on TVs". |
| `GET /api/public/channels?page&per_page&category` | **Unchanged** (now on the docs page) | `{slug,name,meta,category,logo_url(absolute)}`, 50 channels, no streams. An unknown category → 400 `{"error":{"code":"BAD_PARAMETER",…}}`. |
| `GET /api/public/settings` | **Unchanged + new keys** | The same flat keys as `content.settings`, plus `ach.bank`, `ach.routing` and `ach.account` (all empty today), `shop.us_shipping` and `movies.pass_price`. |
| `GET /api/public/products`, `/people`, `/faqs?topic` | **Unchanged** (now on the docs page) | 6 products, 4 people and 23 FAQs, all paged. `faqs` has a `topic` filter (devices, interless, technical, channels). Website content, not for the apps. |
| `POST /api/public/contact` | **Documented in more detail** (spec only, not called) | Required fields: `first_name, last_name, email, phone, question`. Optional: address, city, state and zip, plus a `website` spam-trap field. Answers 201 `{"received":true}`. Limit: 5 per 10 minutes. Not for TV (as before). |
| `POST /api/shop/quote`, `POST /api/shop/orders` | **New** (spec only, not called) | A cart priced in cents. An order returns a Stripe `client_secret` and `publishable_key`. Not for TV. |
| `/api/account/*`: register, login, logout, forgot/reset/change-password, me (GET/POST), check-purchase, checkout, cancel-subscription, purchases, expired | **New on mysda.itulix.com** (spec only, not called) | The spec says they "pass through to the same account service the apps use". `login` takes `{email,password,return_token:true}` and gives a token for `Authorization: Bearer`. `check-purchase` takes `{productId:15, collectionId:null}`: "Any 2xx means yes", and 401 means "No access, or not signed in (see message)". `checkout?productId=15` → 303 to the payment page. These are an *alternative* way in. The apps keep using `sda.wchupload.tulix.net`, which is unchanged. |
| `POST /api/stripe/webhook` | **New** (server-to-server) | Not for apps. |
| Error shape `{"error":{"code","message","detail"}}` | **Changed (more codes)** | It now lists `BAD_PARAMETER` (seen today), `UNKNOWN_PRODUCT`, `OUT_OF_STOCK` and `NO_PRICE`, as well as the four in the contract. Account endpoints use another shape: `{statusCode,message,validationErrors}` in the spec, and `{"message":…}` as measured on `/me`. |
| `GET sda.wchupload.tulix.net/api/content/{8,9,10}/list?limit=200` | **Unchanged** | It answers 206 with `{statusCode,message,data,links,meta}`: 24 TV, 16 Languages and 10 Radio items (50, the same as `/api/public/channels`). Items still carry `sources` and `dvr_url`. |
| `GET livetv.mysdatv.com/api/getdvr.php?id=<stream>` | **Unchanged** | 200 JSON, about 371 KB for `3abn2_live`. Rows are `{id,starttime,endtime,duration,title,descr,thumb,stream,downloadurl,downloadsize}`, the shape the Recordings row reads. No auth. |
| `POST sda.wchupload.tulix.net/api/login`, `…/payments/customer/check-purchase` | **Unchanged** (not called: they need credentials) | They are not part of the mysda.itulix.com docs. Roku (`components/sc/tasks/ScAuthTask.brs`) and Flutter (`lib/src/showcase/data/sc_auth.dart`) still call these hosts. |
| `GET livetv.mysdatv.com/api/getfavoritechurch.php` (old church feed) | **Still up** | 200, about 36 KB. Superseded by `/api/public/churches`, but not switched off. |
| Removed | **None** | Everything the 11-19 contract names still answers. |

### About open question S1 (check-purchase parsing)
The new docs say, for the mysda pass-through check-purchase, that "Any 2xx means
yes", and that 401 means no access or not signed in. That is how our apps already
read the wchupload endpoint: HTTP 200 means yes, and a 401/403 whose message says
"cannot access" or "not purchased" means no. So the docs support the lenient
parse. It is still documentation, not a captured response from a subscribed and
an unsubscribed account, so S1 stays open until those bodies are captured.

## Which apps each change affects

| Change | Roku `main` | Roku `design/showcase` | Flutter `android_tv_new` (Android TV / Fire TV / mobile) | Flutter `tizen_webos_new` (LG / Samsung) | tvOS (Mac) |
|---|---|---|---|---|---|
| Churches | Not used (old backend) | Uses it; **no change** | Still on the old `getfavoritechurch.php` (`sc_churches.dart:10`). The churches part of the contract still holds, so T7 can port it as written. | Uses it; **no change**. CORS is still `*`, which the LG web build needs. | Built to the contract (T4); **no change**. Not checked here (no Mac). |
| Films shape (`access`, `price_cents`, nullable `hls_url`, `/play` + cookie) | — | Affects a future Films row only | Same | Same, plus the next row | Same |
| Paid films / pass / buy (303 → Stripe page as a QR code) | — | Future only | Future only | Future. The LG build is Flutter **web** in a webOS package; film/account endpoints send no CORS headers and a web app can't keep the `/vod/` cookie, so paid films would likely not work there without a backend change. Not tested. | Future only |
| `/api/account/*` on mysda.itulix.com | No change (stays on wchupload) | No change | No change | No change. The same CORS caveat applies if it is ever adopted on LG. | No change |
| `content` marked legacy; new `settings` keys | Not used | Not used (QR links fixed, Q3 b) | Not used | Not used | Not used |
| Donate links: the docs now say "read from `/donate`" | — | QR cards stay fixed on `www.mysdatv.com` pages (owner's Q3 b). Note: the docs now recommend the opposite. | Same, if T7 copies the fixed cards | Same | Same |
| Catalogue, sign-in, check-purchase, getdvr | No change | No change | No change | No change | No change |

## API coverage per platform (added after the owner's note, 2026-11-23)

The owner's note: "we are not covering every updated API endpoint into the apps".
The next task rewrites the API layer on each platform, with tvOS and iOS last
(after Jayce and the Mac mini are ready). Below is what each codebase calls today,
from `git grep` of the URLs on each branch (Roku `source/ components/`, Flutter
`lib/`).

| Endpoint group | Roku `main` | Roku `design/showcase` | Flutter `android_tv_new` | Flutter `tizen_webos_new` | tvOS |
|---|---|---|---|---|---|
| `public/churches` (paged) | no | **yes** (`ScChurchTask`) | no: old `getfavoritechurch.php` | **yes** (`sc_churches.dart`) | built to the contract per T4; not verified here |
| `public/films` + `films/{slug}/play` | no | no | no | no | no |
| `films/{slug}/buy`, `films/pass` (QR of the 303 `Location`) | no | no | no | no | no |
| `public/donate` (QR links) | no | no (fixed links, Q3 b) | no | no | no |
| `public/channels` / `settings` / `products` / `people` / `faqs` | no | no | no | no | no |
| `public/contact` | no | no | no | no | no |
| `account/*` on mysda.itulix.com | no | no | no | no | no |
| `shop/*` | no | no | no | no | no |
| wchupload catalogue / login / check-purchase | yes | yes | yes (`scApiBase` = `sda.wchupload.tulix.net/api`) | yes | yes (per T4) |
| getdvr.php (recordings) | dvrlist/epg on wchupload | yes | yes | yes | ? |
| Other hosts still in the code | `joygo.tulix.net` (home, categories, search, related), `mysdatv.tulix.net` EPG | — | — | — | ? |

What a rewrite has to decide per endpoint (these are not facts yet; they need owner
decisions):
- **Films row:** free films play `hls_url` directly. Paid films need
  `/play` plus the `/vod/` cookie: Roku can send cookies through the Video node's
  HTTP agent, but that is not tried yet. The LG web build likely can't, because of
  no CORS and the SameSite cookie.
- **Buy / pass:** these need the mysda account token
  (`/api/account/login` with `return_token`). It is not known whether a wchupload
  `accessToken` is accepted as that Bearer token. Test it before choosing which
  sign-in the apps use.
- **Donate:** `/public/donate` or the fixed links (Q3 b).
- **Roku `main`:** still on the legacy `joygo.tulix.net` and `mysdatv.tulix.net`
  hosts. Is it being rewritten, or replaced by `design/showcase`?

Side findings in the Flutter repo (`D:/Tulix/mysda`, branch `android_tv_new`),
outside this task, for whoever plans the rewrite:
- `lib/src/core/services/stripe_payment_service.dart:81-83` holds a commented-out
  direct call to `api.stripe.com/v1/payment_intents`, with a Stripe **test secret
  key** (`sk_test_…`) in the source. It is commented out, but the key is in git
  history: rotate it, and delete the block.
- `lib/src/ui/pages/privacy_policy/privacy_policy_page.dart:12-14` describes
  "POCKO Channel" (another client), and `payment_page.dart` /
  `in_app_purchase_service.dart` hold commented-out `pockochannel.13.bozztv.com`
  calls. These are leftovers from a template.

## Suggested amendments to the contract (not applied: this is a report-only task)

1. §4 Films: add `access`, `price_cents` and nullable `hls_url`. Play paid films
   through `GET /api/films/{slug}/play`: 302 plus the cookie on the `/vod/<asset>/`
   path, 403 = can't watch. Buy and pass are POST → 303 → a QR code of `Location`.
2. §3 / §6: write the settings keys as flat strings (`settings["links.donate"]`),
   and mark `content` as legacy.
3. §1: add the new error codes. Note that `/api/account/*` exists as a
   pass-through, but the apps stay on wchupload.
4. Donate QR: the docs now advise reading `/api/public/donate`. This conflicts with
   the owner's Q3 b choice (fixed links). Raise it again only if the owner wants
   to.

## Pipeline notes (/solo)
- Read-only check: no dev loop and no device.
- The independent review and the knowledge harvest were skipped. The brief makes
  them conditional on "a real contract change", and none touches code that exists
  today. The Films change is real but concerns an endpoint nobody has built. If
  the owner counts it, the next step is to update the contract file and the
  knowledge entry `mysdatv-public-api-churches-contract`, and file the learnings
  (that needs LOCK kb).
- Knowledge applied: `mysdatv-public-api-churches-contract`,
  `mysdatv-live-recordings-and-qr-contract`,
  `mysda-showcase-code-layout-and-build-flags` (summary: the LG build is Flutter
  web).

## Evidence
- `evidence/probe-log.txt`: the probe output (every number above).
- `evidence/openapi-2026-11-23.json`: a snapshot of the spec, the baseline for
  the next check.
- `tools/probe.js`: the read-only probe script. Run it as
  `node tools/probe.js <out-dir>`.
- CORS and the account check were measured with `curl` against
  `/api/account/me` (401, no ACAO) and `/api/public/churches` (ACAO `*`).
