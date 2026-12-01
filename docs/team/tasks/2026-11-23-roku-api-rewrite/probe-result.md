# Step 0 — token probe result (2026-11-23, Roku 192.168.0.106, dev build 3.5.10)

The owner signed in on the device (the owner's account). No password was typed by
the agent. Logs hold status codes, messages and key names only.
Raw console: `probe-log-2-raw.txt` (the console replays recent history on connect,
so the owner's sign-in line is in it too).

## On the Roku

| Call | Token | Answer |
|---|---|---|
| Old sign-in `POST sda.wchupload.tulix.net/api/login` (owner's first try, before T16 changed it) | — | Failed on screen ("don't match"). The server's answer was not captured (the app did not log it then). |
| **New** sign-in `POST mysda.itulix.com/api/account/login` `{email,password,return_token:true}` | — | **200** `statusCode=200 message=success`; token 52 chars; no sessionToken |
| `GET mysda.itulix.com/api/account/me` | new (mysda) token | **200** `data{name,lastname,statusId,email,id,hasPaymentMethod,productId}` |
| `POST mysda.itulix.com/api/account/check-purchase` `{productId:15,collectionId:null}` | new token | **500** `message="Unknown"` |
| `POST sda.wchupload.tulix.net/api/payments/customer/check-purchase` (the app's call today) | new token | **500** `message="Unknown"` |

## From the workstation (no credentials)

| Call | Auth | Answer |
|---|---|---|
| mysda check-purchase | none | 401 `{"message":"Sign in first"}` |
| mysda check-purchase | `Bearer junk` | 401 `Unauthenticated.` |
| wchupload check-purchase | none | 401 `Unauthenticated.` |
| wchupload check-purchase | `Bearer junk` | 401 `Unauthenticated.` |
| wchupload `/login` and mysda `/account/login`, made-up gmail address | — | both 401 `Credentials don't match our records` (identical bodies) |
| both logins, `@example.com` / `.invalid` address | — | both 422 `The email field must be a valid email address.` (the domain must have mail) |

## Conclusions
1. The new sign-in works on the Roku and its token is accepted by **both** hosts:
   a junk token gets 401 on both, the real one gets past authentication on both.
   So the app can sign in on mysda and keep or move any call; one account, one token.
2. check-purchase answers **500 "Unknown"** for this account on both hosts, so it is
   the account service, not the host. Whether it means "no subscription" or a
   server fault depends on whether the owner's account has product 15 (asked as Q5).
   The app today reads 500 as "couldn't check" (access "error").
3. Why the owner's first (old) sign-in failed is not known: its answer was not
   logged. The app now logs the status and the server's message for every try.

## Step 0b — redirects and checkout (same day, same device, LOCK roku)

Raw: `probe-log-2-raw.txt` (lines 118-172), `probe-log-4-raw.txt`, `redirect-listener-log.txt`.
Harness: `tools/redirect-auth-listener.js` (A :8771 answers 303 to
`http://<ip>.nip.io:8772/landed`, a different hostname AND port; B logs what arrives).

### roUrlTransfer on a cross-host 303 (Roku OS on 192.168.0.106)
| Header sent to A | Arrived at B |
|---|---|
| `Authorization: Bearer T16-SENTINEL-NOT-A-TOKEN` | **no** |
| `Cookie: t16c=sentinel` | **no** |
| `X-T16: custom` | **yes** |
So on a host change the Roku drops `Authorization` and `Cookie` (modern libcurl
behaviour) but forwards other custom headers (as the KB entry found for
`x-api-key`). The app's Bearer token does not reach Stripe when a 303 is followed.
`GetResponseHeadersArray()` held 11 blocks for this 1-hop chain.

### GET /api/account/checkout?productId=15 with the viewer's token
Followed to the end (HTTP 200, 39-40 header blocks). Location hops, shapes only
(query values and long path segments replaced by their length):
1. `https://sda.wchupload.tulix.net/api/payments/checkout ? accessToken(54) productId(2)`
2. `https://checkout.stripe.com/g/pay/<66 chars> #fragment(358)`

Findings:
- **Hop 1 carries the viewer's session token in its query string.** A QR of the
  first Location would publish the session to anyone who scans or photographs
  the TV. It must never become a QR. (On the website this hop happens inside the
  viewer's own browser.)
- Hop 2 (Stripe) holds no token, but is about 460 characters; the on-device
  encoder stops at version 10 (213 bytes at level M). A QR would need version
  17-18 (85-89 modules) on the 222 px plate.
- Each call creates a Stripe Checkout Session (no charge; Stripe expires it in
  24 h). The probe made 3.
- That Stripe offered a subscription checkout hints that the owner's account has no
  active product 15, which would make check-purchase's 500 a "no" (Q5 asks).
