# Cards: one too wide for either side of a Mac's camera notch gets smaller to fit (fix card)
Fix: a top bar card with a long message stayed under a Mac's camera notch, the middle of its words hidden
Found by: audit 2026-12-12 (a sweep of cards at a real MacBook Pro's notch, after a player case); the user: "Yes, shrink them"
Code: Visions/Cards.lua: ShrinkToFit, StartAt, UnderNotch (new), Arrange, Show, Beside; Visions/CombatVision.lua: Setup (card.fit, cue.barSize)
Clients: both
Base: d45a83e3

## Before / after
- Before: words too wide for the room left or right of the notch: the card stayed in its place, under the camera. On the stand-in a 55 letter error does with the letterbox 5% of the screen high; in game, its letters a quarter narrower, at 8% (the default 3%: it fits).
- After: the words are smaller, just enough to go beside the notch, or to start below it in a tall bar, whichever leaves them bigger. Never under 1.1% of the screen's height (the default letterbox's words are 1.9%): a message that'd need less stays as before, full size.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CardSpan cardNotchClear ShiftCard wordsLeft`, read every hit.)
- Players: none without a notch, or with Keep cards clear of the camera notch off.
- Other features: a row of two or more cards isn't shrunk (its rules as before: cut in, wait); the Sleeping bag line isn't a card. A card up already isn't changed when its row is laid out again. Previews don't go through Cards.lua's rows.
- Other addons: none.
- Tests that encode it: chapternotchmatrix.lua pins a 128 letter card under the notch at the default bar: still too long, unchanged. cardrows.lua and the row matrices stub CardSpan (a width that never shrinks): given up, as before.

## States (the matrix)
Letterbox height (3, 5, 8, 17%) x style x Align x words (7, 26, 55, 128 letters) x notch (none, there, there with the switch off) x another card up or not: 864 cells a client.
Test: Tools/offline/notchfitmatrix.lua forever
Test: Tools/offline/notchfitmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| notch-fit | notch=there words=long bar=5% | full size, under the notch | smaller |
| notch-fit | notch=there words=long bar=8% | full size, under the notch | smaller |
| notch-fit | notch=there words=huge bar=8% | full size, under the notch | smaller |
| notch-fit | notch=there words=medium bar=8% style=subtitle align=center | full size, under the notch | full size |

(The last: only just too wide, so under one unit smaller, which the matrix reads as full size.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/notchfitmatrix.lua | title/chapter, align center, words medium, bar 17%, other up (6 cells a client) | full size | the test read the words' width times the text boost twice (GetStringWidth has the scale in already, since e8ecd21a, v2.1.60); the measurement is fixed, the pin stays full size. No code or behavior change | test arithmetic only: no OK needed |

## Risk
low: only Macs with a notch, only a lone top bar card that was under the camera. The game's own font widths: in game, queue q0b3c (Forever), 6 cards clear of a fake notch. Not proven: the look on a real Mac; retail in game.
Performance: nothing per frame. A card starting alone in the top bar asks for the notch once more; only one caught under it is set up again, one to three times, as it starts.
