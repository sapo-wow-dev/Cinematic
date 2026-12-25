# Range Vision, any distance: test ledger
Goal: the Range row and Distance of Tools/range-vision-menu-plan.md: a distance to your target from items of known range you don't own.
Code: none yet (Visions/RangeHint.lua later). Test: Dev/RangeItemsTest.lua, `/cine debug rangeitems`. Offline: Tools/offline/rangeitemskit.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do items you don't own answer on an enemy target, and for which yards (5, 8, 10, 15, 20, 25, 30, 35, 40, 45)? | forever | YES: 5, 10, 15, 20, 25, 30, 35, 40 (and 100). 8: no item found. 45: two items, not settled (asked once, too early) | run 1, q05f4 |
| Q2 | Out of a fight: plain, nested, the same as your attacks of those yards? | forever | Plain and nested (0 of 43789 pairs broke), same-yards items always agree. Against your attacks: not answered, a warrior 6 has none with a range | run 1, q05f4 |
| Q3 | In a fight: plain, or secret / blocked? | forever | PLAIN: 40 samples, 0 secret, 0 blocked, 0 errors | run 1, q05f4 |
| Q4 | Which items flip at their yards (not just always "no")? | forever | 18 items, 5 to 40 yd (CinematicDB.rangeItemsProbe.forever; ids in q05f4's log) | run 1, q05f4 |
| Q5 | Cost of one question | forever | 0.0034 ms in the fight. The calm 0.0259 was read while that item still answered nothing | run 1, q05f4 |
| Q6 | Does an item answer before its data loads? | forever | NO for most (106 uses readable before loading, 1480 after); just after loading an answer can be nil for a moment | run 1, q05f4 |
| Q7 | Does an icon take the game's cooldown swipe in a fight? | forever | YES: swipe and number drawn (shot) | run 1, q05f4 |
| Q8 | Is the new looks' art in the client? | forever | YES, all seven (shot) | run 1, q05f4 |
| Q1-Q8 | the same | retail | YES to all: items for every yards from 5 to 45, 8 and 45 too; plain in fights; 0.0030 ms; swipe on 4 of 4 icons; all seven art files. Only 5, 8, 10 and 15 were seen flipping (the enemy started under 20 yd off) | run 2, q84a9 |

Left out: friends (Range Vision is enemy only, and a friend asked in a fight may be blocked), enemy plates (the row is about your target),
dungeons (same call; the built feature's run).

Left for the built feature's Forever run: 45 yd, a class with ranged attacks (Q2), an enemy that isn't a beast.

## Plan tree
Picked, both clients: Q3 plain -> the Range slider. The built feature's retail run starts past 45 yd.
- Q3 plain -> the Range slider, with Q4's items as its stops; Q6 no -> ask for their data at login. Yards with no item: the slider skips them.
- Q3 secret or blocked -> no slider; Distance uses items out of fights and your attacks in them.
- Q1 none -> no Range row; Distance from your attacks.
- Q2 differs from your attacks -> the logged "odd" lines say which item: leave it out.
- Q7 no -> the icon shows no cooldown in a fight. Q8 no -> that look isn't listed.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | rangeitems (forever, q05f4) | Q1-Q8 | 45 yd: asked once, right after loading (the test's fault, now asked for 6 s). Your attacks: the warrior has none with a range |
| 2 | 2026-12-25 | rangeitems (retail, q84a9) | Q1-Q8 on retail | 20 to 45 yd saying no: the enemy was never that far. Nor the 40 yd attack against its items past 40 |
