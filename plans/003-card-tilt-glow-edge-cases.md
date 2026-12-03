# 003 · Card tilt and glow: edge cases

Status: **Built 2026-12-02, needs device check** · commit at audit: be05b07 (uncommitted work on top)

The deck card leans with the phone (`CardTilt`) and carries a faint light wash (`CardLightPool`), both driven by `MotionLight` (app/Vocab/CardHeart.swift). They now apply to every deck card. An audit of every surface where a card is drawn or moves found 14 issues. All were fixed in one pass:

| # | Finding | Fix | Where |
|---|---|---|---|
| 1 | `step` gate declared but unused: x/y published every 60 Hz sample | Publish only changes > 0.002 | CardHeart.swift `MotionLight.update` |
| 2 | Only the top card tilted: thrown copy snapped flat; under card flat, then snapped to the tilt when promoted | `CardTilt` on the under card and the thrown copies too | DeckView.swift `behindCard`, `ForEach(flying)` |
| 3 | Word page close: the page landed flat on a tilted card; tilt, light and sensor restarted mid-zoom; 0.35 s ease chopped; stale level | `detailLanding` keeps the deck covered until `onDismiss`; uncover re-levels and eases in from flat (sensor `engage`), no SwiftUI ease | DeckView.swift, CardHeart.swift |
| 4 | Sheets cleared `pageObscured` at the start of their close | `Fogged(obscured:)`; the sheet passes `mounted` | Backdrop.swift, BottomSheet.swift |
| 5 | Card kept swaying while parked under Ask or lifted for delete; dust snapshot froze a tilted card | `CardTilt(on: study == nil && !askOpen && !deleteOpen)` eases flat | DeckView.swift |
| 6 | Page ghost: live light outside obscuring, flat landing over a tilted card | Ghost's CardFace `.pageObscured(true)`; deck covered while `pageGhost != nil` | DeckView.swift |
| 7 | Study cards: light on the back only, sensor running all session | `CardFace(word:lit: false)` in study | StudyCard.swift, Theme.swift |
| 8 | Unseen under card left mounted after every swipe, following the sensor | `underSide = nil` in `flip()` | DeckView.swift |
| 9 | Forward-back tilt read off raw gravity lost sensitivity near upright; held-still auto-straighten | Angles from gravity (lean, pitch = atan2(-g.y, -g.z)); still window 2 s / settle 0.8 s; drift 6 s | CardHeart.swift |
| 10 | Reduce Motion changed at runtime: light kept following / never resumed; tilt snapped | Pool and tilt follow `reduceMotion` live; tilt eases flat | CardHeart.swift |
| 11 | Inactive (Control Center, notifications) stopped the sensor with a snap; stale level on return | `fadeOut()` eases the tilt out over 0.3 s; fresh level on start/active | CardHeart.swift |
| 12 | Fade-delete copy had no light | `CardFace(title:…, restingLight: true)` | DeckView.swift, Theme.swift |
| 13 | Heart arrival replayed after swiping away and back within 1 s | `heartArriving = nil` on index change | DeckView.swift |
| 14 | Unverified render cost (gradient move vs redraw, clip mask, heart's compositingGroup) | Not changed: needs the Core Animation instrument on the phone | — |

Added with the fixes (user-approved): the tilt eases in from flat whenever it starts or re-levels, and a very faint glimmer runs along the card edge nearest the light (white 1 pt stroke, 0.55 light / 0.16 dark at its brightest, gone by the middle). A tilt-aware shadow was deferred (doubts about dark mode); mock it first.

## Feel-check on the phone
- Swipe with the phone tipped: the pose carries from card to card, with no flat/tilted snaps.
- Open and close a word page: the card stays flat until the zoom lands, then eases into the tilt.
- Open and close a sheet: the light rests under the fog and comes back only after the sheet has gone.
- Park Ask and lift for delete: the card eases flat; the dust starts from a flat card.
- Pull down Control Center: the card eases flat (no snap) and comes back eased.
- `-lightLog` (DEBUG) prints each pool's state, the sensor's angles, level and engage once a second.
