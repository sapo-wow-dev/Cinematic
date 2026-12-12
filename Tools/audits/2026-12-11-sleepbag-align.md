# Cards: the Sleeping bag line goes where its Align says (fix card)
Fix: the Sleeping bag line stayed in the top bar's middle (beside a Mac's camera notch) whatever Align said, on its Style tab or its card type's
Found by: player case 2026-12-11 (v2.1.53; replayed offline with the 45 settings of their log: the line 57.82% across, 57.85% on their screenshot)
Code: Visions/SleepingBag.lua: ROWS, Anchor, Place, Span, Join, RowShift; Visions/Cards.lua: TopMiddleCard(at), cardAlign_sleepBag's default; Migrations.lua: ns.SleepBagAlignKeep (sleepBagAlignV1)
Clients: forever (the bag is a Forever item; retail has no such line)
Base: 69a1fe1a

## Before / after
- Before: Align Left or Right picked for Sleeping bag: nothing moved.
- After: the line sits at that end of the top bar (or of the screen's top with no letterbox up), as a card does, in that place's row with the cards. Camp Benefits' minute by the fire is the same line, so it goes there too.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ROW_SPOT RowMember sleepBag cardAlign_sleepBag`, read every hit.)
- Players: nearly everyone has Align untouched, following the Ticker card type (Left): they'd have jumped to the left. So the line comes with Center of its own, as Rested does, and the update turns a saved "follow the type" into Center. Only an Align picked for Sleeping bag itself moves it.
- Saved profiles, backups and shared profiles leave out what equals the default, so the new default (Center) is what they get: the middle, as before. No built-in profile sets it.
- Other features: Cards.lua's rows (the line joins its place's row by a key per place); ns.Cards.TopMiddleCard without a place still means the middle.
- Other addons: none.
- Tests that encode it: cardrows.lua step 10, Dev/CardEventsTest.lua rows step (the line in the middle: its default, unchanged). sleepbag.md ledger: nothing on its place.

## States (the matrix)
Align (untouched from before the update, left, center, right) x letterbox up or not x camera notch or none x a Rested card with the same Align up or not: 32 cells.
Test: Tools/offline/sleepbagalignmatrix.lua forever

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| sleepbag-align | align=left | * | * |
| sleepbag-align | align=right | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only someone who picked Left or Right for Sleeping bag itself. The dot beside Align (reset) puts it back to following the Ticker, so Left: as Rested's. Not proven offline: the real line at the left end in game (queued: cardevents baglign).
Performance: nothing per frame; the place is read twice a second while the line is up, as before (one more comparison).
