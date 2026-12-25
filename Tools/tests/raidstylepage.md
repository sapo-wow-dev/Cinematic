# Party & Raid > Style, one page: test ledger
Goal: the raid frames' one-page Style draws right with real letters and the game's own art, every control works and undoes, a group's own setting reaches a real raid frame, existing looks stay.
Code: Style/RaidPage.lua, Style/UnitPage.lua (MakePage), Style/RaidStyle.lua, Style/PlateCastStyle.lua (own-look keys), Style/Studio/Frames/CombatBand.lua, Migrations.lua (raidLooksV1), Profiles/Share.lua (20270103). Plan: Tools/raid-frames-one-page-plan.md

## Known offline
- raidpage.lua (views, use, go, cost, kit; both clients): 18 views on Forever and 24 on retail fit in English, German and long words; 541 controls each change a setting, are what's drawn, and Undo puts them back; the party as unit frames opens Unit Frames at Party.
- raidlooksmatrix.lua: 309 looks each client, old code against new, 0 changed.
- Found on the way: a page opened for the first time by a link landed on its first page (shown more than once in one frame); fixed in UnitPage.lua, so Unit Frames and Cast Bars too.

## Open questions
| # | Question | Run |
|---|----------|-----|
| Q1 | Do all views fit in real letters, on both clients? | views |
| Q2 | Does every control work and undo in game? | controls |
| Q3 | Is the sample the game's own raid frame (class colors, background tint, power bar, fill)? | real |
| Q4 | Does Raid's own setting reach a real raid frame, All's not taking it over, and the game's look put it back? | real |
| Q5 | What does the page cost? | cost |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (retail) | 2026-12-25 15:50 | `/cine debug raidstylepage` (q9dce) | Q1: 24 views fit in real letters, the 8 pictures match the mock. Q2: 28 controls work and undo. Q5: first page 1.4 ms, a view 1.1 ms (2.1 at most), one setting 8.1 ms. 11 pass, 1 fail | Q3, Q4: a test bug. The game's CompactUnitFrame_SetUnit, called by us, runs its range and health checks, both secret to an addon: the frame wasn't made, and it stayed listening (134 errors, all from the test's own frame). Now only the three calls that set its look, no events |
| 1 (Forever) | 2026-12-25 15:57 | `/cine debug raidstylepage` (q9dce) | Q1: 18 views fit in real letters, the 7 pictures match the mock. Q2: 28 controls work and undo. Q5: first page 1.8 ms, a view 1.1 ms (1.5 at most), one setting 4.6 ms. 11 pass, 1 fail | Q3, Q4: the same test bug (160 errors); it ran before the fix was loaded |
| 2 (both) | 2026-12-25 16:16 Forever, 16:40 retail | `/cine debug raidstylepage real` (q6161) | Q3: background, no power bar and bar colors as the game's (one color on Forever, by class on retail). Q4: Raid's own 140% reaches the real name (10 > 14), all's 80% doesn't take it over, cleared it follows all (8), the game's look puts back 10. 8 pass, 0 fail, no errors on each | Nothing. The real frames' pale edge, shaded bar and the name's place come from the game's updates the test leaves out (highlights, heal prediction, role icon), not compared |
