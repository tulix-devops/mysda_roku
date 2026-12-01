# Plan · live player: Catch-up only for viewers with rights (T26 rework)

Owner (via coordinator, 2026-11-26): "if User has Rights to Catchup, VideoPlayer must
show corresponding Catchup not another LiveChannels when Landscape on TV version", then,
on the live-channels row Roku kept behind Down: "Remove it".

## Goal
In the full-screen live player, a viewer with Catch-up rights (signed in, check-purchase
productId 15 = yes) sees ONLY the playing channel's recordings: no LIVE CHANNELS row, no
tab line, no Up/Down swap. Everyone else (and a channel with no recordings yet) keeps
today's live-channels row.

## Acceptance
- With rights + recordings: recordings row only; Up/Down do nothing; Left/Right/OK as before.
- Without rights: the live strip, no tab line, unchanged hint.
- A late "yes" (or late recordings) never swaps the row while the viewer is using it; it
  swaps when the panel next hides.
- Back from a recording still returns to that channel live, the recording highlighted.
- Contract doc section updated so the other TVs match; the old entry's tab-line text
  marked superseded.
- Device: debug override of the access answer (as 2026-11-19), reverted after.

## Files
components/sc/ScPlayer.brs, components/sc/ScPlayer.xml,
docs/team/knowledge/mysdatv-api-1-5-contract.md,
docs/team/knowledge/mysdatv-live-recordings-and-qr-contract.md.

## Out of scope
The access check itself (S1 open), the catch-up gate in ScScene, phones.
