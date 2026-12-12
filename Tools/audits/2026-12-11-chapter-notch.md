# Cards: a Chapter card's words clear a Mac's camera notch (fix card)
Fix: a Chapter card in the middle of the top bar, such as a battleground's Victory, kept its words under a Mac's camera notch
Found by: audit of a player case 2026-12-11 (a MacBook Pro; replayed offline with their screen and notch)
Code: Visions/CombatVision.lua: Setup (cue.wordsLeft, wordsRight), ns.CardSpan (two more returns); Visions/Cards.lua: Lay, Arrange, FitsWithout
Clients: both
Base: 1271c0e3

## Before / after
- Before: the Chapter style's line, 60% of the screen wide, counted as part of the card, so it fit on neither side of the notch and the words stayed under it.
- After: the words go beside the notch, the nearer side, as every other style's do. The line moves with them.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CardSpan NotchRect spanLeft cardNotchClear`, read every hit.)
- Players: none without a notch. With one: the Chapter cards in the top bar's middle move aside.
- Other features: rows of two or more cards still use the whole width, line included (Lay's n > 1), and so does the bag line's row.
- Other addons: none.
- Tests that encode it: cardrows.lua 12 and the row matrices stub CardSpan with three returns: the whole width is used then, as before.

## States (the matrix)
Style x Align x short or too long words x a notch or none x another card up or not: 72 cells a client.
Test: Tools/offline/chapternotchmatrix.lua forever
Test: Tools/offline/chapternotchmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| chapter-notch | style=chapter align=center words=short notch=there other=none | middle, under the notch | aside |
| chapter-notch | style=chapter align=center words=short notch=there other=up | middle, under the notch, the other gave way | aside, the other gave way |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Macs with a notch, only Chapter cards in the top bar's middle. Their line can run a little closer to one screen edge. Only with the letterbox up, as for every card (one in a bar of its own isn't moved). Not proven offline: the look in game, with the stand-in notch (queued: cardevents bagalign).
Performance: two more numbers kept as a card starts; nothing per frame, no new tables.
