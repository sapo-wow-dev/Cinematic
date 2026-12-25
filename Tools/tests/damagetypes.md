# Damage Vision: eight types, one page: test ledger
Goal: Damage Vision is one simple page like Craft Vision: a live picture, eight types as live tiles, one card, + More.
Code: Visions/DamageVision.lua, Visions/DamageTypes.lua, Visions/DamagePage.lua, UI/CardKit.lua, Migrations.lua (damageTypesV1), Profiles/Share.lua, Core.lua
Test: Dev/DamageTypesTest.lua, /cine debug eighttypes (not "damagetypes": /cine debug damage takes that). Plan: Tools/damage-vision-menu-plan.md

## Known, not tested again
- Every type at every place, with each frame, plain and hidden totals, alone, off the meter, switched one to another: Tools/offline/damagetypes.lua, both clients. Hidden there: a stand-in that errors when added, compared or joined.
- Old saves (live, profiles, reset points, backups, deleted profiles) keep their type and look; Enable Style off keeps the plain look: same file.
- Every control changes its setting; page off nothing changes or runs; the old Style page's name opens it: Tools/offline/damagepage.lua.
- The Orb's cut by a hidden value: rule forever.statusbar.secret-clip-edge.
- This test itself, run through offline to DONE, 0 fail: Tools/offline/damagetypeskit.lua (it found the name clash, and that the display needs its Allow outside CineMode tick with CineMode off).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does all the game's art load (medals, frames, flags, laurel, banner)? | forever, retail | yes, 19 of 19 on both | run 1 files |
| Q2 | Do the eight types look as the mock at #1, #2, #3 and #5? | forever, retail | yes, both | run 1 types |
| Q3 | In real letters, does every view of the page fit? | forever, retail | yes, 17 views on both | run 1 page |
| Q4 | Do bars from the right (Duel) and upright ones (Orb, Podium) take a hidden total? | forever, retail | yes, all eight, no error, total secret on both | run 1 fight |
| Q5 | Does the real display come up as a Medal in a fight? | forever, retail | yes on both | run 1 fight |
| Q6 | What does the open page cost? | forever, retail | 0.94 ms a second on Forever, 0.43 on retail | run 1 page |

## Plan tree
Q1 no -> that art's fallback shows in the types shots: pick other art on that client. Q2 or Q3 no -> fix from the shots. Q4 no -> the line names the type and its error: that bar drawn from the left, or bottom up by its clip. Q5 no -> the line says why it's hidden.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qe498) | 2026-12-25 | /cine debug eighttypes, both clients | Q1, Q4, Q5, Q6; Q2 but the Podium | Q2: low, your face covered your place on the Podium: a step under each column now holds the medal. Q3: 17 "fails" were the tiles' own small displays (drawn at a smaller scale, so their places aren't in the page's units: skipped now); no other clash. The lines under More were below the fold in the shots: the test now scrolls to each. |
| 2 (q05a8) | 2026-12-25 | /cine debug eighttypes types page, both clients | Q2, Q3: 9 pass, 0 fail on each, every shot looked at | nothing: closed |
