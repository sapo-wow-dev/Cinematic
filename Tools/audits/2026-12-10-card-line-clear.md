# Cards: a card taking its line keeps other lines on the game's frame (fix card)
Fix: when the Error messages or Quest progress card took its line, the game's line frame was cleared whole, so another line still showing on it (a quest's "5/8", "Inventory is full.") went too
Found by: checkup 2026-12-10 (Tools/checkups.md)
Code: Visions/CardMoments.lua: the UIErrorsFrame AddMessage hook (OtherShowing, Take: new)
Clients: both
Base: 4a3eba95^

## Before / after
- Before: Quest progress off, a quest's "Wolf slain: 1/8" shows in the game's line; a second later "Ability is not ready yet." comes and Error messages' card takes it: the frame is cleared, the quest's count gone after one second. The same with "Inventory is full." and a quest count taken by its card.
- After: a line no card took, written within the frame's own time a line stays (its visible time plus its fade, 2.5 s on the game's frame; 5 s if it can't be read), keeps the frame as it is: the other line stays, and the card's own line shows beside its card. Nothing else written in that time: cleared as before. A count or error a card took doesn't count as another line (a fast run of counts clears as ever).

## Who relies on the old behavior
(`python -I Tools/audit.py refs ErrorLine QuestLine UIErrorsFrame`, every hit read.)
- Players: those with Error messages or Quest progress ticked (Card Vision). The card's own line now shows beside it for up to 2.5 s when another line is up: the trade the checkup picked (never lose a line the player didn't get a card for).
- Other features: Discovered's card (same hook) clears as before; a Discovered line its card took isn't "another line", one it didn't is. Effects.lua's hide boxes set the frame's alpha, untouched.
- Other addons: none hook the frame's Clear.
- Tests that encode it: Tools/offline/errorcard.lua, questprogress.lua, errorcardmatrix.lua, errorcardcostmatrix.lua, discoverdefault.lua (each kept, below); Dev/CardEventsTest.lua steps 7 and 8 (a quest line or red line alone: cleared as ever). No ledger, no engine rule.

## States (the matrix)
Which card takes a line (error, quest count), the line before it (none, a yellow info line, a quest count), how long before (1 s, 10 s), Quest progress's row on/off; both clients. 24 cells a client.
Test: Tools/offline/cardlineclearmatrix.lua forever
Test: Tools/offline/cardlineclearmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-line-clear | taker=error other=info age=1s | none | info+error |
| card-line-clear | taker=error other=count age=1s questRow=off | none | count+error |
| card-line-clear | taker=quest other=info age=1s questRow=on | none | info+count |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a player sees the game's own line beside its card for up to 2.5 s when another line was written just before (rare: two lines in 2.5 s). Pinned offline on a stand-in frame with no visible time (the 5 s fallback). Not proven offline: the game's frame's GetTimeVisible/GetFadeDuration answers (2 and 0.5 in UIErrorsFrame.xml) and a line the game fades early by its own ID (ResetMessageFadeByID).
