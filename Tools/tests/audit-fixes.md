# Visions audit fixes, 2026-12-29: test ledger
Goal: the fixes of the 2026-12-29 audit that only the game can settle.
Code: UI/HideUI.lua, Plates/PlateParts.lua, Visions/CombatVision.lua. Cards: Tools/audits/2026-12-29-*.md. Offline: the cards' matrices.
In game: `/cine debug auditfixes` (Dev/CheckupFixesTest.lua, at its end).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game bring the Cooldown Manager's bars up as the UI comes back after a CineShot? | forever | YES: Essential, Utility and Tracked Buffs once each, 3 CineShots of 3; Tracked Bars never | q5b90 |
| Q2 | Are they hidden again within a second, each time? | forever | YES: never seen up on a drawn frame | q5b90 |
| Q3 | Our name's color changed with nothing told: do the name and its title follow on a real plate? | forever | YES, together: 0.26 s and 0.23 s after | qefe4; a real reaction change: offline only (titlecolormatrix) |
| Q4 | How long till a letterbox of fights only counts as up at a real fight's start (0.1 s allowed)? | forever | 0.055 s, the boss card at 0.101 s | q5b90 |
| Q5 | No letterbox in a real fight: no boss card, and one in the middle still comes? | forever | YES, both | q5b90 |

## Plan tree
Q1 no -> the report's cause is something else: the step's log has each bar's alpha over time. Q2 no -> the pass runs before the game's reset: run it a frame later.
Q3 name no -> the name's own color stays old (the other half of the report), title follows from that. Q4 over 0.1 s -> BAR_WAIT becomes the measured time with room.
Not in the run: Entering combat's card in the boss's place (offline only: the made-up encounter can't start before a real fight does).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q5b90 | 2026-12-29 | auditfixes | Q1, Q2, Q4, Q5 | Q3: the test colored the game's own text on the plate, which our name doesn't go by (rule forever.plate.npc-name-white said it is always white). Test bug: now it changes the color our name goes by |
| qefe4 | 2026-12-29 | auditfixes title | Q3 | none |
