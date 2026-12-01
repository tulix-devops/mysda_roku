# Server fault: check-purchase answers 500 "Unknown" for a subscribed account

Found by T16 (Roku mySDAtv), 2026-11-23. The owner confirmed the account is
subscribed to product 15 (Q5, 2026-11-23). For the API / account-service team.

## What happens
For the owner's account (subscribed, per the owner), signed in on a Roku
through `POST https://mysda.itulix.com/api/account/login` with `return_token: true`:

| Request (Bearer = that account's token) | Answer |
|---|---|
| `GET https://mysda.itulix.com/api/account/me` | 200 `{statusCode:200, message:"success", data:{id,name,lastname,email,statusId,productId,hasPaymentMethod}}` |
| `POST https://mysda.itulix.com/api/account/check-purchase` `{"productId":15,"collectionId":null}` | **500** `{"statusCode":500,"message":"Unknown","errorStackTrace":""}` |
| `POST https://sda.wchupload.tulix.net/api/payments/customer/check-purchase` same body (the call every app makes today) | **500** same body |
| `GET https://mysda.itulix.com/api/account/checkout?productId=15` | 303 → `sda.wchupload.tulix.net/api/payments/checkout?accessToken=…&productId=15` → 303 → a Stripe Checkout page (it offers to subscribe again) |

Controls (no credentials, from a workstation): both check-purchase endpoints
answer 401 `Unauthenticated.` / `Sign in first` with no token or a junk token. So
the token is accepted; the failure is after authentication, in the account
service (both hosts give the identical body, consistent with mysda passing
through).

The spec (1.1.0) says check-purchase answers 200 "Has access" or 401 "No access,
or not signed in". 500 is not documented.

Account state from `GET /api/account/me` (measured on the Roku, 22:0x local):
`productId=15`, `statusId=1`, `hasPaymentMethod=false`. So the service itself
says the account is on product 15, yet check-purchase fails. One guess to check
first: a product-15 account with **no payment method** (for example one unlocked
by a donation, as the app's donate card promises) may send the lookup down a
Stripe-subscription path that throws.

## Why it matters
- Every app reads check-purchase to unlock catch-up (recordings). A subscriber
  for whom it answers 500 cannot watch recordings on any platform: the apps show
  "couldn't check, try again". This is not a Roku-only issue: Flutter and the old
  Roku build call the same wchupload endpoint.
- Checkout offering this subscriber a new subscription suggests the service does
  not see the subscription at all (a data problem), or fails while looking it up.

## Also seen (security, same chain)
`/api/account/checkout`'s first redirect puts the viewer's session token in the
query string (`?accessToken=<54 chars>`). On the website it stays in the viewer's
browser, but it lands in server and proxy logs and browser history, and a TV app
must never draw it as a QR code. A one-time code or a server-side session would
avoid it.

## To reproduce
Sign in with a subscribed account (`POST /api/account/login`,
`{"email":…,"password":…,"return_token":true}`), then `POST
/api/account/check-purchase` with `Authorization: Bearer <token>` and
`{"productId":15,"collectionId":null}`. Server logs for "Unknown" at that time
(2026-11-23, about 21:30-21:45 local) should show the exception.

Evidence: `probe-result.md`, `probe-log-2-raw.txt`, `probe-log-4-raw.txt` in this folder.
