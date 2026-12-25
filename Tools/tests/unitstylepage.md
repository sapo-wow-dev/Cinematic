# Unit Frames > Style, two one-page tabs: test ledger
Goal: Unit Frames and Cast Bars on the one-page layout draw right with real letters and art, every control works and undoes, a frame's own setting reaches the real frame, existing looks stay.
Code: Style/UnitPage.lua, Style/RowKit.lua, Style/UnitStyle.lua, Style/PlateCastStyle.lua, Style/Studio/Frames/CombatBand.lua, Migrations.lua (ownLooksV1), Profiles/Share.lua. Plan: Tools/unit-frames-one-page-plan.md

## Known offline
- unitpage.lua (views, use, cost, kit; both clients): 86 views fit in English and long words; 582 controls each change a setting, are what's drawn, and Undo puts them back.
- ownlooksmatrix.lua: 1030 looks each client, old code against new, 0 changed; the user's own saves, 0 changed.
- Your cast bar locked to your frame in Edit Mode is a sample of its own (found by castframe.lua, 2026-12-25: it kept the locked size).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (Forever) | 2026-12-25 13:07 | `/cine debug unitstylepage` (q25dc) | Q1: 86 views fit in real letters. Q3: a frame's own name size reaches the real player frame, the rest follow all. Q4: first page 14.9 / 1.5 ms, a view 3.6 / 0.8 ms, one setting 10.9 / 5.0 ms. 24 pass, 2 fail, no errors | Q2 for Cast Bars' own settings: the player's bars go by "The game's", so their controls were off and the test had nothing to use (test bug: it now sets them to All's). The shots showed the Bars box without the mana bar, the Spell name box over the bar, and a dark line over the spark: all three fixed, seen offline only as box edges |
| 1 (retail) | 2026-12-25 13:41 | `/cine debug unitstylepage` (q25dc) | Started before the fixes. Q1: 86 views fit. Q3: as on Forever. Q4: first page 15.0 / 1.5 ms, a view 3.6 / 0.8 ms, one setting 10.3 / 1.5 ms. 24 pass, 2 fail, no errors | The same test bug and the same three flaws as on Forever. Retail's health art starts at its bar's top, so the Bars box is trimmed on Forever only |
| 2 (retail) | 2026-12-25 13:47 | `/cine debug unitstylepage views controls` (qfee0) | Q2: every control works and undoes, a cast bar's own too (11 and 14 used). Q5: the Bars and Spell name boxes sit right. 13 pass, 0 fail, no errors | Q5's dark line over the spark: unchanged, the crop never ran (GetAtlasInfo's file was taken, not its filename). Fixed; the views now fail if a spark isn't trimmed. Forever's run (q5887) shows it |
| 3 (Forever) | 2026-12-25 14:08 | `/cine debug unitstylepage views controls` (q5887) | Q2: every control works and undoes, a cast bar's own too. Q5: both boxes sit right. 13 pass, 0 fail, no errors | The dark line over your cast bar's spark (one pixel high, large sample only): still there with the spark's art trimmed (the art moved, the line didn't), so it isn't the spark's cut-out. Trim taken out again. Cause open; next time any run touches this page, log the sample's regions with a rect at the line, don't guess a third fix |
