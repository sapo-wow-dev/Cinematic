# Cards: the Sleeping bag's Style tab shows only what its line follows (fix card)
Fix: the Sleeping bag's Style tab had every card's settings, and most did nothing: it's a line in the top bar, not a card
Found by: player case 2026-12-11 (four settings changed on that tab looking for the line's place; none of them did anything)
Code: Visions/CardsPage.lua: LookGrid(bagLine), LINE_GROUPS, OwnNames, Parts(groups), CreateCardStylePanel, CardSizeShare
Clients: forever (retail has no such line; its tab is made as before)
Base: 061ad933

## Before / after
- Before: Where, Move, Stays, Edge pulse, Icon, No letterbox, Style, Animation, Size, Capitals, Word per line, Outline color and the Small lines shown for the Sleeping bag, none of them used. The preview followed them.
- After: for the Sleeping bag only Align, Scale, Font, Color, Outline and Shadow, and the preview is its line in the top bar. Every other card's tab is the same.

## Who relies on the old behavior
(`python -I Tools/audit.py refs LookGrid Parts OwnNames CardSizeShare CreateCardStylePanel`, read every hit.)
- Players: a setting changed there that did nothing stays saved, not shown and not counted under "of its own".
- Other features: LookGrid also makes the Card Types tab (no bagLine: the same); Parts also makes the Settings tab (no groups: the same).
- Other addons: none.
- Tests that encode it: none on the Sleeping bag's Style tab.

## States (the matrix)
The card picked x the one picked before it (shown and hidden again) x its Place in a bar or not x a Size of its own or not.
Test: Tools/offline/cardstylelinematrix.lua forever

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-style-tab | card=sleepBag | * | In the bar,Align,Scale,Text,Font,Color,Outline,Shadow |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one card's tab. Layout checked in the Menu Lab (build.py --menu forever "only=card style,card=sleepBag,on=cards,on=visions": clean). Not proven offline: the preview's own drawing (queued: cardevents bagalign).
Performance: only with the page open. Its rows (about 12 controls) are made once, with the page; nothing outside Settings.
