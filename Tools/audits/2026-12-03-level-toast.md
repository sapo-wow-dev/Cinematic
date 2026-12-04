# Level up card: the game's banner skipped only on WoW Forever and only when the card may show (fix card)
Fix: the game's "You've Reached Level N" banner was skipped whenever the Level up card was ticked: on retail too (made for Forever), and when its Show in row said not here, so the player got neither
Found by: release review 2026-12-03 (v2.1.40); the user picked "fix both"
Code: Visions/CardMoments.lua: ns.SkipLevelToast
Clients: both
Base: c63d9ac8

## Before / after
- Before: Level up ticked: the banner skipped on every client with the toast manager, whatever its Show in row said.
- After: skipped only on WoW Forever, and only when the card is allowed here and now (ns.CardAllowed: its row, Card Vision on, its tab). Otherwise the game's banner shows.

## Who relies on the old behavior
- Players: retail players with Level up ticked get the game's banner back (with our card too, as before 31a07b0b).
- Other features: Cards.Fire (unchanged); the fight check after it (unchanged).
- Other addons: none.
- Tests that encode it: Dev/LevelUpCardTest.lua (in game, Forever: card allowed, unchanged).

## States (the matrix)
The card ticked or not, its Show in row here or not, the client.
Test: Tools/offline/leveltoastmatrix.lua forever
Test: Tools/offline/leveltoastmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| level-toast | client=forever card=ticked row=not-here | banner=skipped | banner=kept |
| level-toast | client=retail card=ticked row=here | banner=skipped | banner=kept |
| level-toast | client=retail card=ticked row=not-here | banner=skipped | banner=kept |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one row read per level-up toast. Not proven offline: a card held through a fight past its hold (the banner already skipped then).
