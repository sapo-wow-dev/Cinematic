# Better Blizz Plates' quest marks: test ledger
Goal: with only an NPC's name kept up in CineMode, BetterBlizzPlates' quest mark ("?" to hand in, "!" on a mob) sits beside the name, not beside a bar that's gone (Papyrus on Discord, 2026-12-26, French client, a screenshot).
Code: Plates/PlateQuestMarks.lua (shared with EnhanceQoL's mark, which was in PlateParts), Support/BetterBlizzPlates.lua, RefreshQuestIcon in Plates/PlateParts.lua, the switch bbpMoveIcons on Addon Support; Dev/BetterBlizzPlatesSupportTest.lua (the ready recipe and `/cine debug bbpsupport`); offline: Tools/offline/platequestmarks.lua, Tools/offline/questmarkleftout.lua.
Notes on the addon: Tools/addon-kit/addons/BetterBlizzPlates.md

## Questions
| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q1 | Name or title alone: is each mark beside what shows, at its strength? | forever | qf554: NO for a title alone, by the shot: it went by the see-through name, up and left of the title. Fixed (LineForMark in PlateParts). YES (qd0b0): 80 looks, 60 at titles alone, 0 wrong; the shot shows 4 marks right beside 3 titles and a name |
| Q2 | Does it stay there when BBP draws it again? | forever | YES (qd0b0): 40 looks after 3 redraws, 0 wrong; and after the switch goes off and on, 40 looks, 0 wrong |
| Q3 | Switch off: is it the player's picture? | forever | YES (qf554's shot): the marks float up and left of titles alone, as in the report |
| Q4 | CineMode off: on BBP's own spot, at full? | forever | YES (qf554): 10 marks, 0 moved, 0 faint |
| Q5 | Is no mark left held on a plate that's gone? | forever | YES (qf554): 0 stray, 0 double |
| Q6 | Names alone: are the target and friend icons on the text you see, and on BBP's spot with the switch off or CineMode off? | forever | q96f8: YES by the numbers (0 of 160 looks wrong, 80 icons right with CineMode off), but by the shot the arrow's tip stood in the letters, and the test's own "?" covered the friend icon. Arrow lifted 6. YES (qc4e2's shot 110635: 4 NPCs and 3 near players by name alone, each arrow clear over the letters, each friend icon left of the name) |
| Q7 | Do the class icon and party pointer go with the bar on friendly players: up, name alone, plate hidden, up again? | forever | q96f8: plates up, hidden, up again: YES (40 players, 0 wrong). Name alone: YES (qc4e2: 21 players' names alone, 44 icons, all gone; by the shot too) |

## Not covered in game
- A real friend, guildmate or party member: the test answers BBP's "in your group / guild?" itself, BBP's code draws.
- EnhanceQoL's mark after its code moved (offline only: found, held, let go of as the plate goes).
- A real quest: BBP's own Test option draws the marks.
- Retail.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qf554) | 2026-12-26 | bbpsupport | Q3 Q4 Q5 | Q1, Q2: the test took the see-through name for what shows, so it skipped the titles alone (1 plate looked at) and passed marks beside nothing; the shot showed it. Test and code fixed |
| 2 (q36c7) | 2026-12-26 | bbpsupport solo name update before list | none new (Q3 again) | Q1, Q2: the player was running through Stormwind, no NPC text in view, 0 looks with the switch on. The test now waits for standing still with 2 texts at full before each look, and logs what it left out (a text not at full, a mark not showing), so 0 looks says why |
| 3 (qd0b0) | 2026-12-26 | bbpsupport solo name update before list | Q1 Q2 (Q3 again) | none: done on forever |
| 4 (q96f8) | 2026-12-29 | bbpsupport solo icons players list | Q6 and Q7 in part | The arrow touched the letters (code fixed); the test left the player's Respect boxes on, so no players' names came up, and never asked for one. It now waits for a name and fails without one |
| 5 (qc4e2) | 2026-12-29 | bbpsupport solo icons players list | Q6 Q7 | none: done on forever. Its 3 FAILs ("never showed") were the test's: it drew the icons before the NPCs were in view. It now draws them once you stand still (not run since) |
