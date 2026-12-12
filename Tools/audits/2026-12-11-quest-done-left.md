# Cards: a finished objective stays left when you picked Left (fix card)
Fix: a finished objective ("Wolf (Complete)") played in the top bar's middle even with Left picked for the card, or for its card type
Found by: player case 2026-12-11 (v2.1.53, Quest progress and the Ticker on Left in their log; "done in the middle" took any left end for the one it comes with)
Code: Visions/CardMoments.lua: DoneLook; Visions/Cards.lua: ns.CardPicked (new)
Clients: both
Base: 4f7ed307

## Before / after
- Before: Align Right or Center picked for Quest progress was kept for a finished objective, Left wasn't: it went to the middle.
- After: Left is kept too, picked on the card's own Style tab or on its card type's. Nothing picked: the middle, as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs DoneLook cardQuestDoneCenter cardAlign_questProgress CardStyleIsOwn`, read every hit.)
- Players: only one who picked Left and sees finished objectives in the middle: they go left. The count and the finished line are then in one spot, the newer replacing the older there (as with Right).
- Other features: QuestLine compares the two Aligns to put the count away first: one spot, the card replaces it.
- No built-in profile or update sets Left for Quest progress or the Ticker.
- Other addons: none.
- Tests that encode it: questdonematrix.lua "left" is nothing picked (saved "default"): unchanged, passes.

## States (the matrix)
"Done in the middle" on or off x its own Align x its card type's x Style on, off, or the card's Style tab off x a count card up or not: 144 cells a client.
Test: Tools/offline/questdoneleftmatrix.lua forever
Test: Tools/offline/questdoneleftmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-done-left | center=on own=left style=on | left=- center=Pelt:Complete right=- | left=Pelt:Complete center=- right=- |
| quest-done-left | center=on own=none type=left style=on | left=- center=Pelt:Complete right=- | left=Pelt:Complete center=- right=- |
| quest-done-left | center=on type=left style=taboff | left=- center=Pelt:Complete right=- | left=Pelt:Complete center=- right=- |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one card, only with Left picked. Not proven offline: nothing new (queued with the others: cardevents bagalign).
Performance: a few setting reads when a finished objective's card plays; nothing per frame.
