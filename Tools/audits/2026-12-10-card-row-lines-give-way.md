# Cards: a line in a bar's row gives way to the cards, never the newest card (fix card)
Fix: with CineMode's letterbox up and a line in a bar's row (the Sleeping bag line), a card coming with no room for all of them was dropped from the fit check in place of the line, so it went beside the others with no room and drew over them
Found by: checkup 2026-12-10, while fixing card-row-cut-in (the user asked for it the same day)
Code: Visions/Cards.lua: Arrange ("the cards alone" step)
Clients: both
Base: 3d34ecf4

## Before / after
- Before: the Sleeping bag line up in the top bar's middle beside Entering combat; an error too long to fit beside Entering combat comes: the line was put away and the error card went beside anyway, over Entering combat (the game's red line taken). An error that fits beside Entering combat but not with the line too: shown, the line put away, but the error left where it'd be alone, over Entering combat. Arrange's list is sorted by age (Lay) before the lines are cut off its end, so the newest card, not the older line, was cut.
- After: the lines are picked out of the list, whatever their place: no room for the line, it's put away and the cards are weighed alone; no room for the card even then, it's left to the rules as before (an error to the game, the line stays). With room for all, no line, or a line newer than the cards: as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs Arrange RowMember RowJoin`, the relevant hits read.)
- Players: those with the Sleeping bag line (Card Vision's Sleeping bag) on with CineMode's letterbox up, when a card comes to the top bar's middle with it.
- Other features: the Sleeping bag line (RowMember, RowJoin, RowShift) is the only row member; its put-away rule (cards first) is what this keeps.
- Other addons: none.
- Tests that encode it: Tools/offline/cardrows.lua (9: a line and Rested side by side, no room: the line put away; 10: the real Sleeping bag line), Tools/tests/card-events-tab.md (Sleeping bag line + Rested side by side and back). Kept, below.

## States (the matrix)
The line (off, 200 wide, 1500 wide), Entering combat up in the row or not, the error's words (fit beside all, only without the line, not even beside Entering combat); both clients, 18 cells a client.
Test: Tools/offline/cardrowlinesmatrix.lua forever
Test: Tools/offline/cardrowlinesmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-row-lines | combat=up words=long line=small | error=card line=away overlap | error=card line=away |
| card-row-lines | combat=up words=long line=wide | error=card line=away overlap | error=card line=away |
| card-row-lines | combat=up words=wider line=small | error=card line=away overlap | error=left line=placed |
| card-row-lines | combat=up words=wider line=wide | error=card line=away overlap | error=left line=placed |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with a line in the row and a card that doesn't fit with it. Pinned offline on stand-in spans (20 a letter, the line a fixed box). Not proven offline: the real Sleeping bag line's span next to a real card's (CombatVision.lua's Setup) in game.
Performance: the same pass over the list as before (one loop, no table made), only when the lines don't fit.
