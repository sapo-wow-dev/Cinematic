# Level up: the game's banner kept when our card doesn't come (fix card)
Fix: WoW Forever, no card and no banner at a level up
Found by: audit 2026-12-29 (the user picked it)
Code: Visions/CardMoments.lua: ns.SkipLevelToast; Visions/Cards.lua: ns.Cards.Unsettled
Clients: forever
Base: 7cb91f07

## Before / after
- Before: with the card in the letterbox's bar, none up and No letterbox on Don't show, the banner was skipped and no card came. The same in the 5 s after a fight with In a fight on Don't show.
- After: the banner shows.

## Who relies on the old behavior
- Players: none
- Other features: none
- Other addons: none found.
- Tests that encode it: leveltoastmatrix.lua (card 2026-12-03-level-toast.md): unchanged

## States (the matrix)
The card ticked, its row, its spot, a letterbox, a fight (on, just over), its In a fight row.
Test: Tools/offline/leveltoastbarmatrix.lua forever
Test: Tools/offline/leveltoastbarmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| level-toast-bar | client=forever card=ticked row=here spot=bar letterbox=none | banner=skipped card=no | banner=kept card=no |
| level-toast-bar | client=forever card=ticked row=here fight=just-over infight=skip | banner=skipped card=no | banner=kept card=no |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only where no card came.
Cost: one look at the card's settings a level up.
