# Cards: a Discovered card that's only waiting leaves the game's line (fix card)
Fix: ns.Cards.Fire says true for a card shown and for one only waiting (behind a bigger card, another addon's title). Discovered took both as shown: the game's "Discovered:" line and zone text went, and the place was kept as had with its card, even when the card was then dropped (6 s behind a bigger one)
Found by: audit 2026-12-11 finding 2 (the user: "Fix 1, 3, 5", then this one; fight hold: "A: hide now, card after")
Code: Visions/CardMoments.lua: Discovered(), ns.DiscoverHasIt, ns.DiscoverShowing (new), ns.DiscoverPlace; Visions/ZoneCard.lua: Shows, Decide
Clients: both
Base: 8f596afe^

## Before / after
- Before: you find Goldshire while Level up's card is up. Discovered's card waits behind it; the game's yellow "Discovered: Goldshire" and its subzone text go at once. Level up's card plays on past 6 s: Discovered's is dropped, and Goldshire's name never showed. Its line again later: gone too (kept as "shown").
- After: the game's line and subzone text stay while Discovered's card waits; the card plays when its turn comes. The place is kept with no card (true), so a repeat line stays. Held through a fight (its In a fight: Wait till after): as before, the game's go now and the card plays after the fight (the user's pick, A; lost if the fight runs past 5 min). Shown at once: as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs DiscoverHasIt DiscoverPlace HideGameDiscovered shownAt`, every hit read.)
- Players: Discovered card on; only when its card can't show at once (a bigger card up in its spot, DaylightUI's zone title).
- Other features: ZoneCard.lua: DiscoverHasIt (Zone card stands aside: now "fired", shown or waiting, unchanged in meaning for a shown card), its `discovered` hide (now only shown), Decide (Discovered waiting: the game's lines back, no Zone card), Hold's end (DiscoverHasIt: unchanged). Carded (shownAt: unchanged meaning, only set for a shown card now). The again-line fix (d43364fb): "shown" now only for a card on screen or held.
- Other addons: DaylightUI's title wait (Support/DaylightUI.lua, ns.AddCardWait): its wait now leaves the game's line, as their title's up.
- Tests that encode it: discoveredline.lua (DiscoverPlace's true for a shown card: unchanged), Dev/ZoneCardTest.lua steps "after" and 9 (shown cards only), discoveragainmatrix, zonecardholdmatrix, cardlineclearmatrix: unchanged.

## States (the matrix)
How it can't show (free / behind Level up's card / held through a fight / shown in a fight / another addon's title) x found by the game's line or by its name showing (the game's count: not discovered) x the Zone card on/off, per client: 20 cells.
Test: Tools/offline/discoverwaitmatrix.lua forever
Test: Tools/offline/discoverwaitmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| discover-wait | state=behind | card=waiting line=gone text=hidden zone=none kept=shown later=shown | card=waiting line=shown text=shown zone=none kept=true later=shown |
| discover-wait | state=addonwait | card=waiting line=gone text=hidden zone=none kept=shown later=shown | card=waiting line=shown text=shown zone=none kept=true later=shown |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a Discovered card that can't show at once; the name shows (the game's, then the card's) where before it could be lost. Not proven offline: a real bigger card in the same spot and DaylightUI's title in game (the kit test's waiting step stands in a forced Level up card).
