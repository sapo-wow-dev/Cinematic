# Card Vision: top bar cards beside a Mac's notch when the row no longer fits (fix card)
Fix: with a camera notch, two cards up beside it whose row no longer fit (the UI's scale changed, a line joined) went back under the notch, on each other; and the notch's spot read in the frame after a scale change could stay the old one (5b9ac46e)
Found by: release review 2026-12-11 (v2.1.51)
Code: Visions/Cards.lua: Arrange (its not-strict fallback); Effects.lua: ns.notchWatch (ns.NotchForget, ns.NotchRefitLater)
Clients: both (acts only on a Mac with a notch)
Base: 1f18860e

## Before / after
- Before: cards already up that no longer fit their row went to shift 0: a top center card under the camera notch, two of them on top of each other there. A scale change with no world cover shown cleared the kept notch spot once, and a row laid out before the game moved UIParent kept the old size.
- After: each such card goes where it would be alone, beside the notch (two can share that spot, as before the notch work when a row didn't fit); the notch spot is read again a frame after every screen, scale or notch change.

## Who relies on the old behavior
(`python -I Tools/audit.py refs Arrange NotchRect notchKept RefitWorldCovers`)
- Players: Windows and Macs without a notch: Lay with one card and no notch gives shift 0, as before (cardrows.lua's steps 1-11 unchanged).
- Other features: the Sleeping bag line (a row member) is laid out by the same Arrange; a line alone is placed the same way.
- Other addons: none.
- Tests that encode it: Tools/offline/cardrows.lua (rows, notch steps), Tools/offline/notchgap.lua (the kept notch spot).

## States (the matrix)
The notch as it was (the row fits beside it) or wider (no room either side for both, room for one).
Test: Tools/offline/cardrows.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| notch-row-fallback | notch=wider | combatIn=under error=under | combatIn=clear error=clear |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Macs with a camera notch and two top center cards up when the row stops fitting. Not proven offline: the frame-later notch read in game (the stand-in has no notch); a question for the Mac notch request's ledger.
