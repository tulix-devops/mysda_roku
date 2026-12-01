# T26 — paid Movies & Series on Roku (mySDA API 1.6.0)

Owner (via Sylas, 2026-11-25): paid items carry a price; tapping one asks the
play endpoint whether this viewer may watch; if not, a popup with QR codes to
the website's buy pages and a "Check Payment" button that asks again without
rebuilding the screen. TV popup = "Buy + pass QR". Price tag only when the
item has a price; never a "Free" label. Same branch
`solo/2026-11-25-mysda-api-1-5` (not yet created; see report).

## API (checked 2026-11-25: spec 1.6.0 in `api/`, live probes beside it)
- Lists: `access` FREE|PAID, `price_cents` (null = free or pass-only),
  `hls_url` FREE only, `play_url`, `buy_url` PAID only (episode: its series'),
  `movies_pass {price_cents, buy_url}`.
- `GET /api/films/{slug}/play?format=json` (+ `Authorization: Bearer`):
  200 `{hls_url, expires_at}`; 401 SIGN_IN_REQUIRED / 403 PURCHASE_REQUIRED
  `{error{code,message}, buy_url, pass_url, pass_price_cents}`; 404; 503 VOD_LOCK_OFF.
  Live: test-movie (PAID, price null) → 401 without a token AND with a bad one.

## Acceptance
1. Movies row: a PAID film with a price shows "$4.99" as its tag; pass-only and
   FREE films show their length (no "Free", no "Movies pass" tag).
   Series row: a priced PAID series shows its price as the tag. Series page:
   the price on the counts line.
2. PAID episodes are listed (were dropped: no hls_url) and open through /play.
3. OK on any PAID film/episode → "Opening…" → /play:
   200 plays (signed URL, no cookie); 401 → popup with QRs + "Log in";
   403 → popup with QRs + "Check payment"; 503 → "Paid videos can't play right
   now"; 404 → "isn't available"; no network → Try again.
4. Popup: buy card (only when the item has a price) + Movies pass card, each a
   QR drawn on the device from the API's URL, with kicker / price / short URL;
   status line beside the buttons. Check payment: same popup, status
   "Checking payment…", then plays (200) or "Not paid yet…" (403) — nothing
   else on the popup changes.
5. A free episode that ends with a PAID episode next hands over to the same
   gate (plays if bought, else the popup).
6. Popup layout written into `docs/team/knowledge/mysdatv-api-1-5-contract.md`
   as the TV reference (Flutter TVs and Apple TV match it).

## Files
ScFilmTask.brs/.xml (parse, play), ScData.brs (cards, items, price), ScScene
.brs/.xml (gate, popup), new widgets/ScBuyPopup.brs/.xml, ScQrCard (on-device
`url` code), ScSeries.brs (paid episodes, price), ScPlayer.brs (next paid
episode hand-off), fixture server copy in `tools/`, contract doc.

## Out of scope
Mobile (Flutter, T27/T28). Calling the POST buy/pass endpoints (never).
Re-asking /play when a 6-h signed URL runs out mid-playback (films are far
shorter; noted). A "Buy" pill on the Series page (decision below, ask owner).
