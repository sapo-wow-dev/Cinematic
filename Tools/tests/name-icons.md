# Class and role icons beside names: test ledger
Goal: a player's role and class icon in front of their name while it shows alone; off until turned on.
Code: Plates/NameIcons.lua, PlateParts.lua, PlateGuild.lua, NameRowLook.lua, NamePage.lua, NameSample.lua; plan Tools/name-icons-plan.md.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Class of an enemy player first seen in a fight | forever | open; hidden = no icon, no error, asked again as the fight ends | offline nameicons |
| Q2 | Class and role of group members in a dungeon | forever | open; same fallback | offline nameicons |
| Q3 | Icons right beside a real name, at the right size, 100% and 150% | both | icons YES (20 names Forever, 1 retail: place and size right); the band round them: YES on both once fixed (33 bands Forever, 1 retail) | qc80e, q0997 |
| Q4 | Friendly players outside a dungeon | retail | YES, class read and drawn (Silvermoon) | qc80e |
| Q5 | Do the Icons views and the nine-row pages fit in real letters | both | YES, 91 / 82 views, 0 wrong; every page shot looked at | qc80e |
| Q6 | Do names with icons off look as before | both | YES, 516 kinds of name a client the same | namesaftermatrix before and after |

Not covered by run 1: Q1 and Q2 unless you happen to be in one; the log says class and role as read for each player seen.

## Plan tree (step 3)
Q3 off to one side or too big: the log has the size and the shots show by how much; change GAP or the 100% size, no new probe.
Q1 or Q2 hidden: nothing to build, the fallback is in. Readable: nothing to build.

## Offline
nameicons.lua (25 checks, both clients), namepage.lua views / use / kit, namesaftermatrix, Menu Lab both clients, upgrade-check, rulewalk.
Speed: city-still-forever, icons off: the same calls into the game, 11.9 KB/s garbage before and after.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qc80e | 2026-12-25 | namestylepage views controls icons (both) | Q3 for the icons, Q4, Q5 | the band on Forever: sized by the name's own scale (0.66), not as drawn; the test had no check of it, only a shot |
| q0997 | 2026-12-25 | namestylepage icons (both) | Q3 in full: every band measured round its icons and name | Q1 and Q2: need a fight and a dungeon; the fallback is built and checked offline |

## Reevaluation before run 4
- Broke: "a text's GetScale is its size on the plate". A Forever name that ignores its plate's scale has one of its own. It was so before icons: every band and glow on a near Forever name was short.
- Unknown: the band round icons and name on Forever after the fix; the same with your target's plate grown (offline only so far). Q1 and Q2 stay open, they need a fight or a dungeon, and the fallback is built.
- Covers: step icons, now with every band measured against its name and icons, and the shot. views and controls are proven, left out. Not the grown target: the shot has none.
