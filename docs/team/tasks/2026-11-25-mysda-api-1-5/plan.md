# Plan — T26: mySDAtv Roku on mySDA API 1.5.0

Owner's spec (2026-11-25, relayed by the coordinator): Movies + Series (with
episodes) under Catch Up; church QRs to the website page (`page_url`), no
in-app YouTube; Account QR cards from the API, TV only, the same on every TV.
Builds on T16's uncommitted rewrite (2026-11-23-roku-api-rewrite) — kept as is.
The owner is away and pre-approved routine decisions: each is recorded in
`report-roku.md` under Decisions.

API (https://mysda.itulix.com/api/public/openapi.json, 1.5.0, measured
2026-11-25): films 0, series 0, account-qrs 2, churches 237 (all with
`page_url`). Films and episodes are always FREE: play `hls_url`, no sign-in.

## Goal / acceptance
1. **Catch Up holds Movies and Series.** A "Movies" row (GET /public/films,
   every page) and a "Series" row (GET /public/series, every page) on the
   Catch-up screen, before the recording rows. Home's T16 "Films" row goes.
   OK on a movie plays its `hls_url`.
2. **Series → seasons → episodes → play.** OK on a series opens a Series page
   over Catch-up (like the channel page): poster, title, year/genre,
   seasons/episodes count, description; one pill per season
   (GET /public/series/{slug}); the season's episodes as a row
   (GET /public/series/{slug}/episodes?season=N, paged, the next page loaded
   when focus nears the end). OK plays the episode; at its end the next
   loaded episode plays. Back closes the page onto Catch-up.
3. **Empty and failure states.** No films/series: no rows (Catch-up is its
   recordings, as today). Series page: "Loading…", "No episodes to watch
   yet", "This series isn't available any more" (404), "Couldn't reach
   mySDAtv — press OK to try again" (network), each tested.
4. **Churches QR = `page_url`.** The church panel's code encodes the church's
   website page (`https://mysda.itulix.com/churches/<slug>`, checked); the
   hint says the page plays the church's videos; `youtube_url` and
   `embed_url` are never used. No page_url → "No link for this church".
5. **Account QR cards from GET /public/account-qrs.** One card per item in API
   order: `label` small above `title`, then `description`, beside the PNG
   from `qr_png_url` (picture left, text right), cards side by side. On
   Account and on Log in (the two screens that showed the old hard-coded
   pair). The hard-coded join/give codes go. No items / API down → no cards.
6. **Fixtures.** The API has no films or series, so the flow is tested with
   local fixtures: a dev-only manifest key (`sc_fixture_base`, injected by
   `deploy.ps1 -Fixtures`, honoured only when `roAppInfo.IsDev()`) points the
   films/series calls at a fixture server on the PC. Never in a store zip.
7. Device proof on the dev Roku: Catch-up with fixture rows, Series page,
   episode playing (ECP media-player), empty Catch-up against the live API,
   church QR decoding to page_url, Account cards decoding to the API links.

## Files expected
- `components/sc/tasks/ScFilmTask.brs/.xml` — kinds series, seriesDetail, episodes
- `components/sc/screens/ScSeries.brs/.xml` (new) — the Series page
- `components/sc/screens/ScCatchup.brs/.xml` — Movies + Series rows
- `components/sc/screens/ScHome.brs` — Films row removed
- `components/sc/ScScene.brs/.xml` — series list after boot, series page overlay, account-qrs
- `components/sc/ScPlayer.brs` — episode line, next episode
- `components/sc/screens/ScChurches.brs` + `tasks/ScChurchTask.brs/.xml` — page_url
- `components/sc/widgets/ScQrCard.brs/.xml` — PNG mode
- `components/sc/screens/ScAccount.*`, `ScSignIn.*`, `source/ScLinks.brs` — API cards
- `components/sc/tasks/ScSiteTask.*` — account-qrs
- `source/ScData.brs`, `ScGlobals.brs`, `ScNet.brs`, `ScUi.brs` — helpers, fields, fixture base
- `tools/deploy.ps1` — `-Fixtures <base>`
- task folder `tools/` — fixture server + fixtures, QR decode, checks

## Out of scope
Phones (Flutter/iOS: other workers), payments, film detail screen, search,
resume list, the PAID film path T16 built (kept, unused: 1.5.0 has only FREE).
