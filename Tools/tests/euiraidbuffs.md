# EllesmereUI raid buff overview: test ledger
Goal: its raid buff strip (new in v10.2.3, retail only) fades in CineMode by a row of its own, its cast button with it.
Code: Support/EllesmereUI.lua (row euiRaidBuffOverview), Dev/EllesmereUISupportTest.lua (the ready recipe and `/cine debug euiraidbuffs`); offline: Tools/offline/euiraidbuffs.lua.
Notes on the addon: Tools/addon-kit/addons/EllesmereUI.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the strip and its cast button hide by the row, stay hidden through its own refresh, and come back? | retail | open | offline yes |
| Q2 | Does the hidden cast button take no clicks, and take them again once up? | retail | open | offline yes |
| Q3 | Does the mouse on the hidden cast button bring the strip up in CineMode? | retail | open | offline yes |
| Q4 | Does its own dimming (0.45) as a fight starts leave it hidden, nothing blocked? | retail | open | offline yes |
| Q5 | Is every other frame EllesmereUI draws on retail covered, and do our features read the same (addon kit)? | retail | open | |

NOT PROVEN IN GAME. Committed so by the user's choice (2026-12-24): EllesmereUI is only on Forever here, where the overview never loads. "offline yes" is Tools/offline/euiraidbuffs.lua, a stand-in written from its code. On a retail client with EllesmereUI: `/cine debug euiraidbuffs`, then the addon kit.

## Plan tree
- Q1 or Q4 no: log who set the alpha (the hook is hookAlpha), then follow it.
- Q2 no: the click walk missed the button (made after the scan?): log its entry.
- Q3 no: log ns.IsEntryHovered for both entries before changing the row.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|