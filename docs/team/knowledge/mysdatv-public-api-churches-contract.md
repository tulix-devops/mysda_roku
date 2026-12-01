---
topic: mysdatv-public-api-churches-contract
summary: mysda.itulix.com API as measured 2026-11-19 and 2026-11-23 - paged churches quirks, account login token shared with wchupload, channels join, films, donate, checkout traps, check-purchase 500; for Flutter/tvOS ports
platform: roku
applies-to: [mysdatv]
observed-in: [mysdatv]
date: 2026-11-23
source-task: mysdatv/docs/team/tasks/2026-11-19-public-api-churches/; extended 2026-11-23 from mysdatv/docs/team/tasks/2026-11-23-roku-api-rewrite/
---

# mysda.itulix.com public API and account API (mysdatv)

## Fact

Full churches contract (shape, ordering rules, D-pad loading plan, flat-list plan):
`docs/team/tasks/2026-11-19-public-api-churches/api-contract.md`. This entry holds
what an agent would otherwise rediscover. Part 1 probed 2026-11-19 (no auth), part 2
2026-11-23 (Roku dev build 3.5.10, the owner's account, plus workstation calls).

### 1. Churches (2026-11-19)

`GET https://mysda.itulix.com/api/public/churches?page&per_page&state` returns
`{churches[], states[], paging{page,per_page,total,pages}}`, ordered state, city, name.

- **A page past the end repeats the last page** (never empty). Stop on
  `paging.pages`; "load until empty" loops forever.
- **Invalid `per_page` silently becomes 50.** Only 12, 24, 50, 100 are honoured.
- **`state` is case-insensitive;** an unknown state gives `total 0, pages 1, []`.
- **`states[]` (all 42, with counts) is in every response,** whatever the filter,
  so the state list needs no second call.
- **Cities are cut to their first word** for 19 churches ("San", "Santa", "Bay").
  Backend data fault; shown as-is.
- **`image_url` and `description` are null for all churches.**
- **A true duplicate only matches after cleaning:** "Oakwood University Church"
  and "... (256) 837-1255" share city and link. Clean phone numbers out of names
  BEFORE the dedupe. The subtitle (server total 237) then exceeds the listed sum
  (236); a fully loaded state shows its listed row count (Alabama 6, not 7).
- **237 churches in total.** The owner expected 1000+. Verified as backend data,
  not a client filter: unknown params (status, active, all, include_hidden,
  country, limit...) change nothing, and a full walk at 12 per page gives 237
  distinct. The old feed also has 237.
- `/api/public/openapi.json` lists six GETs the docs page omits: `donate`,
  `channels`, `settings`, `products`, `people`, `faqs` (now measured, below).

### 2. Account and session (2026-11-23)

- **Sign-in:** `POST /api/account/login` `{email,password,return_token:true}` gives
  200 and a 52-char token (no `sessionToken`). **That one token is accepted by BOTH
  mysda.itulix.com and sda.wchupload.tulix.net:** a junk token gets 401 on both,
  the real one passes authentication on both. One sign-in serves every call.
  The old wchupload `/login` and the mysda login give identical 401 bodies
  ("Credentials don't match our records") for a made-up address.
- **Laravel `email` validation rejects domains without mail** (`@example.com`,
  `.invalid`): 422 "The email field must be a valid email address." Use a real
  domain in tests.
- `GET /api/account/me` (Bearer) gives 200 `data{id,name,lastname,email,statusId,
  productId,hasPaymentMethod}`. `POST /api/account/logout` gives 200.
- **check-purchase answers 500 `"Unknown"` for the owner's subscribed account**
  (`me`: productId 15, statusId 1, `hasPaymentMethod` false), on BOTH hosts. 401
  `Sign in first` / `Unauthenticated.` without a good token. A server fault, not
  a "no": reported in `docs/team/tasks/2026-11-23-roku-api-rewrite/server-fault-check-purchase-500.md`.
  Apps must treat 500 as "couldn't check", never as "no access". Guess to check
  first: a product-15 account with no payment method.
- **`GET /api/account/checkout?productId=15`** 303s to a wchupload URL whose QUERY
  holds the viewer's session token (`accessToken`, 54 chars), then to Stripe.
  **Never draw hop 1 as a QR** (it publishes the session); it also lands in server
  logs. The Stripe Checkout URL is ~460 chars (66-char path + 358-char fragment),
  beyond the on-device encoder's version 10 (213 bytes at M). Each call creates a
  real Checkout Session (24 h expiry, no charge).

### 3. Public data (2026-11-23)

- **`/api/public/channels?category=`** (no streams) joins the wchupload catalogue by
  normalised name: TV 24/24, radio 10/10, languages 15/16. The one miss is a
  wchupload typo ("3ABN Francis Network"). mysda owns order, names and `meta`;
  wchupload keeps ids, streams, DVR ids and logos.
- **`/api/public/films`** is empty (0 films on 2026-11-23); no film exists yet, so
  `/api/films/{slug}/play` is unproven with a real film (404 path proven).
  **Read `/play`'s answer from the FIRST `Location`:** roUrlTransfer follows the
  302 itself without the cookie, so the final response is not the answer. The
  paid cookie comes from `Set-Cookie`.
- **`/api/public/donate`** gives `page_url` (a mysda.itulix.com/donate page), card
  and crypto links. **`/api/public/settings`** gives phones, email, Movies pass
  price and `links.app`. Validate every link from them (see
  [[qr-payload-needs-link-grade-validation]]).
- FAQs are all about the mySDAtv box and INTERLESS (firmware, HDMI) with HTML
  answers: left out.

### 4. Where subscriptions are sold (2026-11-23)

apps.mysdatv.com takes the subscription: log in, open `/watch/<catalogue id>` (same
ids as the Roku catalogue), "Purchase Required", the **Purchase Access** button.
Its `/profile` only cancels; it sells no films (films are sold on
mysda.itulix.com/films/<slug>).

## SUPERSEDED 2026-11-25 by [[mysdatv-api-1-5-contract]]

API 1.5.0: church QR = `page_url` (youtube_url/embed_url never used, "drop rows without
a link" no longer applies); the `/public/donate` lookup, donate fallback and the fixed
sign-up/donate QR targets (Q7, Q9 below) are replaced by `/public/account-qrs` cards;
films/series now exist as endpoints (still 0 items live). Read the new entry first.

## Superseded statements (from the 2026-11-19 version of this entry)

- "Stays on the old backend: login, check-purchase" - login, `me` and logout now
  go to mysda; check-purchase is called on mysda for mysda sessions. The channel
  catalogue and streams, `getdvr.php`, recordings and schedules still stay on
  wchupload and getdvr.php.
- "Not used: the owner kept the QR card links fixed" - the donate QR now reads
  `page_url` (Q7); [[mysdatv-live-recordings-and-qr-contract]] lists the old
  card targets.

## Owner decisions (2026-11-23)

- **Q6: no payment QR.** Send viewers, in words, to apps.mysdatv.com (subscribe)
  and mysda.itulix.com/films/<slug> (films). Rejected: a Stripe QR.
- **Q7:** the donate QR encodes `page_url` from `/public/donate`, fixed
  www.mysdatv.com donation page as fallback.
- **Q9:** the sign-up QR card points to https://apps.mysdatv.com/register/; donate
  card text "Give by card, crypto or Zelle."
- **Q8:** logout through the API (200 on device).

## Why it matters

The docs page misses the past-the-end repeat, the silent `per_page` fallback, the
shared token, the checkout token-in-URL and the check-purchase 500. A Flutter or
tvOS port would rediscover each one.

## How to apply

- Page by `paging.pages`, read the `per_page` that comes back, send `state` as
  given in `states[]`.
- Order: trim, clean names, drop rows without name or link, then dedupe.
- Sign in once on mysda; send that token to both hosts.
- Join channels by normalised name; keep unmatched wchupload channels at the end.
- Keep a link from `links.app` or `page_url` only if the WHOLE value matches a
  host-anchored https pattern, else use the fixed address.
- If the owner asks again about the count, point at the verification above;
  the fix is a backend import, not a client change.

## Related

[[mysdatv-church-directory-api]], [[mysdatv-live-recordings-and-qr-contract]], [[list-lookahead-recheck-on-page-land-and-last-page-stop]], [[qr-payload-needs-link-grade-validation]], [[urltransfer-follows-redirects-and-forwards-custom-headers]], [[secondary-feed-must-not-join-the-boot-gate]], [[laravel-api-needs-accept-json-header]]
