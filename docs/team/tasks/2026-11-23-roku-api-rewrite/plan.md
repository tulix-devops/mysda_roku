# T16 — Roku mySDAtv on the mysda.itulix.com API (plan, waiting for Q1)

Branch: `production-latest` (owner's name, pre-approved), cut from
`design/showcase` at 8563c56. It already holds all of `main` (0 behind, 23 ahead).
Local commits only; nothing is pushed.

Source: T15's report `docs/team/tasks/2026-11-23-api-docs-check/report.md` and
its spec snapshot (1.1.0, 31 operations). Re-measured today (2026-11-23):
- `GET /api/public/films` still returns `total: 0`. **No film exists**, so no film
  path (free or paid) can be shown on the TV until operators publish one.
- `GET /api/public/channels`: 50 channels (24 TV, 16 languages, 10 radio), the same
  count as the wchupload catalogue, **with no stream addresses** (the spec says so).
  Joined to wchupload by exact name: 48 of 50 match. The 2 misses are spelling
  ("Hope Channel" vs "HopeChannel"). A name compared without spaces, case and
  punctuation should match all 50 (to be checked in code).
  Probe: `tools/channel-join-probe.js`.
- `GET /api/public/donate`: card (Stripe), crypto (every.org) and page_url links.

## Goal
The Roku app uses every mysda.itulix.com endpoint that applies to a TV app. The old
hosts stay only where the new API has nothing yet (the spec's "Not in this API
yet": live stream addresses, the programme guide). Recordings stay on getdvr.php.

## Endpoint by endpoint, in build order

| # | Endpoint | Roku use | Today |
|---|---|---|---|
| 0 | `GET /api/account/me`, `POST /api/account/check-purchase` with the token the Roku already stores (wchupload `accessToken`) | **Probe first, no UI change.** A debug build calls both with `Authorization: Bearer <stored token>` and logs **only the status codes**. This answers "is the current token accepted". It needs a signed-in Roku (the owner signs in on the device if it is not signed in; I never type a password). Needs LOCK roku. | not used |
| 1 | `POST /api/account/login` `{email,password,return_token:true}` | Log in screen. Chosen in **Q2** from step 0's result: keep the wchupload login and send its token to mysda, or switch to the mysda login. The stored registry record stays readable, so a viewer who is signed in stays signed in. | wchupload `/login` |
| 2 | `POST /api/account/check-purchase` `{productId:15}` | The catch-up gate. "Any 2xx = yes", 401 = no or signed out (read the message). | wchupload |
| 3 | `GET /api/account/me` | Name and email on Account. | from the login answer |
| 4 | `POST /api/account/logout` | Sign out (best effort, then clear the record). | registry only |
| 5 | `GET /api/account/checkout?productId=15` | A signed-in viewer without a subscription gets a "Scan to subscribe" QR of the 303 `Location`. roUrlTransfer follows redirects with no off switch (KB), so the `Location` is read from the response header chain. | QR of www.mysdatv.com |
| 6 | `GET /api/public/channels` (+ `category`) | Order, names, categories and logos of Channels / Languages / Radio. Streams and DVR ids still come from wchupload, joined by the name. A wchupload channel with no match is kept at the end (a playable channel is never lost). If mysda is down, the app uses wchupload alone, as today. | wchupload only |
| 7 | `GET /api/public/films` (paged) | A Films row on Home, **hidden while the list is empty** (it is empty today). Detail shows `access`, `price_cents`, `duration_s` and `year`. | not built |
| 8 | `GET /api/films/{slug}/play` | Play: FREE uses `hls_url`. PAID: call `/play` with the token, take the `mysda_vod_<asset>` cookie, and hand it to the Video node through an `roHttpAgent` (cookies on). 302 = can watch, 403 = buy or pass. **Needs a real PAID film to prove on the Roku** (a later Q). | not built |
| 9 | `POST /api/films/{slug}/buy`, `POST /api/films/pass` | On 403: two QR codes, "Buy this film" ($ from `price_cents`) and "Movies pass" ($ from `settings["movies.pass_price"]`), each the 303 `Location`. After paying, "I've paid" asks `/play` again. | not built |
| 10 | `GET /api/public/donate` | The Donate QR card. **Owner decision (later Q)**: the API's link (the docs say to read it from here) or the fixed www.mysdatv.com page (your Q3 b on 2026-11-19). | fixed link |
| 11 | `GET /api/public/settings`, `GET /api/public/faqs?topic=devices,technical` | A small "Help" panel on Account: the support phone/email from settings, and the device/technical FAQs. Optional: say if you want it cut. | none |

Every answer is untrusted data: QR links must be https with a known host
(`checkout.stripe.com`, `donate.stripe.com`, `www.every.org`, `mysda.itulix.com`),
or they are not drawn. The token goes only to the constant https base, with
certificates on, as the KB rule for roUrlTransfer redirects says.

## What I will NOT do
- Shop (`/shop/quote`, `/shop/orders`), products, people, `POST /public/contact`:
  website or mobile only (a card form on a TV is not workable).
- Register, forgot/reset/change password, `POST /account/me`, cancel-subscription,
  purchases, `/account/expired`, `/films/return`, the Stripe webhook: website or
  server only. A TV viewer is sent to the website by QR.
- `GET /public/content`: legacy, replaced by the paged endpoints.
- Live stream addresses and recordings: they stay on wchupload and getdvr.php,
  because the API has no streams or programme guide yet.
- Roku `main` is not touched until you decide what happens to it (a later Q).
- Flutter, tvOS and other repos are not touched; nothing is pushed.

## Open decisions (asked one at a time, as numbered questions, when reached)
- Sign-in path, after step 0's measurement.
- Test films: operators publish one FREE and one PAID film marked "Show in apps",
  so steps 7-9 can be proven on the Roku (and a pass or purchase on a test account
  for the 302 path).
- Donate: API links or fixed links.
- Roku `main`: rewrite it, or let `production-latest` replace it.

## Acceptance
- Each endpoint in steps 1-11 is called by the app and seen working on the Roku,
  with screenshots in `screenshots/` (the Films row only once a film exists;
  until then its empty and 404 paths are what is proven).
- Signed-in viewers stay signed in across the update.
- An independent review (reviewer agent) with no HIGH finding open.
- Knowledge filed (LOCK kb).

## Files expected
`source/ScNet.brs`, `source/ScLinks.brs`, `components/sc/tasks/ScAuthTask.*`,
`components/sc/tasks/ScFeedTask.*`, new `ScFilmTask` and `ScFilms` screen,
`components/sc/ScPlayer.brs` (HttpAgent cookie), `components/sc/ScScene.brs`,
`components/sc/screens/ScAccount.*`, `ScHome.*`, `ScSignIn.*`.
