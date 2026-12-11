# Cards: a card cuts in on a bar's row only where it fits, and a no room is kept (fix card)
Fix: with CineMode's letterbox up, a card cutting in on a row's least important card (or replacing its own event's card) cut it even when it didn't fit in its place beside the rest, so that card vanished early and the new one never showed (an error card: lost, the game's line gone too); and each card that came to a busy row with no room was drawn, measured, put away and logged again every time
Found by: checkup 2026-12-10 (the user picked both)
Code: Visions/Cards.lua: Fire (row branch), Beside, Next, Arrange, Lay (dry), FitsWithout (new), the safety stop
Clients: both
Base: a918ded0

## Before / after
- Before: Kill streak and a Rested card side by side in the top bar's middle; Entering combat comes, too wide to fit beside Kill streak even in the Rested card's place: the Rested card faded out at once, and Entering combat waited behind Kill streak (shown only if Kill streak ended within 6 s, else dropped). The same when a card replaced its own event's card with wider words: an error replacing an error beside Entering combat with a longer line was cut, and the new one dropped after 2 s with the game's red line already taken away: no error shown at all. And in a fight with Entering combat up and no room, every red line ("Not enough rage" again and again) drew a card, measured it, put it away and wrote a log line.
- After: it cuts in only if it fits in the row in the place of the card it cuts (measured while it's tried beside them, or in a free lane for its own event's card). Else that card keeps its time and the new one waits for room like one behind a more important card (an error: left to the game, its line stays). A no room is kept till a row is laid out again (a card comes or goes in any row, a line joins or leaves, the screen's width, other words): the same card again costs a few compares, no drawing, no log line. With room beside, in place, or no letterbox: as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs Beside FitsWithout "shows next"`, every relevant hit read.)
- Players: anyone with CineMode's letterbox up and two cards in one bar's place (Entering combat with an error, a Ticker card with Rested). No setting changes.
- Other features: Error messages (CardMoments.lua's ErrorLine) asks Fire; a no now leaves the line to the game, as it already does for a bigger card up with no room. The Sleeping bag line (a row member) untouched: FitsWithout weighs cards only, as Arrange's strict check does. Inspect's Recent tab: a new reason "No room for it beside the cards up in its bar" (English; no translations till the release).
- Other addons: none.
- Tests that encode it: Tools/offline/cardrows.lua (no room: the game's line stays; a newer error replaces the first beside Entering combat: shorter words, still fits), errorcard.lua (same spot, no room), discoveronce.lua (the main spot's "shows next" line: no row, unchanged), questprogress.lua, Dev/CardEventsTest.lua (no room beside a long name: no error card), ledger Tools/tests/card-events-tab.md. All kept, below.

## States (the matrix)
Cut-in: letterbox up or not (CineMode off: the one spot), what's up (A, a more important card, and B, or B alone), the card coming (more important than B, B's own event, an error replacing an error B), its words (fit beside both, fit only in B's place, fit only alone); both clients, 36 cells a client.
Retry: what keeps the error from fitting (a long name beside it, a top left card the row would touch), what changes before it comes again (nothing, the card in the row gone, the left card gone, the screen wider, fewer words, other words as wide); both clients, 12 cells a client: none may change.
Test: Tools/offline/cardcutinmatrix.lua forever
Test: Tools/offline/cardcutinmatrix.lua retail
Test: Tools/offline/cardrowretrymatrix.lua forever
Test: Tools/offline/cardrowretrymatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-row-cut-in | letterbox=on up=A+B comer=higher words=wider | fire=yes B=cut C=later | fire=yes B=kept C=later |
| card-row-cut-in | letterbox=on up=A+B comer=same words=wider | fire=yes B=cut C=later | fire=yes B=kept C=later |
| card-row-cut-in | letterbox=on up=A+B comer=sameNow words=wider | fire=yes B=cut C=never | fire=no B=kept C=never |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only with the letterbox up and a card that doesn't fit beside the others even in the place of the one it would cut (or its own event's card, wider words). Such a card now waits (or an error is left to the game) where before the card up was cut and the new one mostly never showed. The kept no room is dropped on every row change (Arrange, a card's end, the safety stop) and keyed by the card's event, words, look and the screen's width; pinned by card-row-retry. Not proven offline: the real spans (CombatVision.lua's Setup, the matrices use a 20-a-letter stand-in), a card's look changed in the settings while the same no-room card repeats (the look's table is the same, so the kept answer stands till the row changes: a second at most in a fight), a full row of three (no free lane to measure in: it cuts as before). Not fixed here, found on the way (old code too): Arrange's strict check sorts the list by age before dropping the lines, so with a line older than the fresh card the card is dropped and the line kept: a card can go beside the others with no room (a Sleeping bag line up, a long name, then an error).
Performance: a card coming to a busy row with no room, the same words again before the row changes: was Start (PlayCard: fonts, rim copies, bleed, click), Arrange, ClearCard, the spans string (one string a card in the row plus the line) and ns.Log, every time; now UIParent:GetWidth, two issecretvalue and eight compares, no garbage. Offline (stand-in game, Forever, the same red line 50 times beside Entering combat and a long name): PlayCard 50 -> 0, ns.Log 50 -> 0, garbage 5.66 -> 0.58 KB a try (the rest is Fire's own Note), 8 -> 1 ms for the 50. A cut-in with other cards up asks FitsWithout once (a CardSpan per card, no table made); an own event's card with other cards up and new words is drawn once more to measure it (one Start + ClearCard per such card, the old code's later Beside try does the same).
