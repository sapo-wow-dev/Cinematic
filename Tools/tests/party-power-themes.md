# Party power bar in the style themes: test ledger
Goal: a party member's mana, rage or energy bar shows its own color and amount in every style theme
Code: Style/UnitStyle.lua (DressBar, DressSkin, StripMasks, FitBars), Style/StyleThemes.lua (DressBarShape)
Report: Forever, v2.1.74 (2026-12-25), Hearthside: the power bar has the health's color and never goes down; Adventurer is fine

## Read in the code
- The party's own frames, not the raid-style ones: Hearthside and Adventurer dress raid tiles the same (RaidStyle.lua, isTile).
- Adventurer ("open") cuts each fill to its bar with a mask of ours (DressBarShape). Hearthside and the other shape themes take the game's masks off (StripMasks) and put none on.
- The game's PartyMemberFrame UpdateArt sets the health fill's atlas at its own size, moves the power bar back to its own place, and says its masks are there "to avoid any overflow". It runs on each roster change.
- So a health fill hanging over the power bar, uncut, fits the report. NOT PROVEN: what the engine does with the fill's size, and which bar draws on top.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Is the power bar wrong in Hearthside when the theme was on before the party frames came up? | forever | NO with you in each frame, bars full (shots); part empty: open | run 1, run 2 |
| Q2 | Is it wrong when the theme is picked with the frames up, and in which themes? | forever | NO in all 17, bars full (shots); part empty: open | run 1, run 2 |
| Q3 | Does the health fill hang under its bar with no mask on it, or do the two bars overlap? | forever | Once dressed the bars are 2 apart. The fill's place is secret, so the shot decides it. After the game's redraw: open | run 1, run 2 |
| Q4 | Which color, art and layer has each fill then? | forever | Dressed: the theme's health color, the power's own (1 1 0, energy), both ARTWORK 0, level 3; no mask in the shape themes, ours in Adventurer, the game's in Codex and the slabs | run 1 |
| Q5 | After the game's own redraw (UpdateArt), is the game's art back on the health bar at its own size, and the power bar moved into it? | forever | YES: the power bar 3 px into the health bar and under it, its number hidden (Hearthside, forge, codex); on Adventurer it stays on top and readable: the player's report | run 3, shots 082628, 082636 |
| Q6 | Does our dress put that right (then the fix is to dress after UpdateArt)? | forever | YES, every theme | run 3, shot 082631 |
| Q7 | Are the housing pieces Hearthside is drawn with on this client, where they were measured? | forever | YES, all used but the spare planks2 (no such atlas) | run 3, qb4ef |
| Q8 | Do the round window, the wood sign and the timber panels look right on the real frames, at 70, 100 and 130 %? | forever | YES, 1920x1200, every shot looked at (at 130 % the pet's window overlaps the player's); tooltip YES (run 3) | run 5 |
| Q9 | The elite dragon round the window: outside its rim? Needs an elite target | forever | open, not in run 3 | - |
| Q10 | The fix (UnitStyle.lua later.Redrawn, 2026-12-26): bars right after the game's redraw, its own as Edit Mode opens and the copied one? | forever | YES: 8 of the game's own redraws heard, five themes right, mana seen | run 4 |
| Q11 | Are a member's bars and name protected (then in a fight the fix waits for its end)? | forever | Bars YES, name no: in a fight it waits for the end | run 4 |

## Plan tree
Q3 fill hangs -> a plain mask of ours, the bar's size, on every bar whose game mask we take off. Bars overlap -> place them again after the game's UpdateArt. Neither, but Q4's color is wrong -> the power color path (PowerTint, later.Again). All right in every theme -> it needs real members (their power type changing): the next run is in a group.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q66f9) | 2026-12-25 | `/cine debug themeart 7` | Q4, Q1 and Q2 for full bars | Its PASS judged nothing: a fill's place is secret, and "not judged" counted as fine. Bars were full, so one that never goes down couldn't show. The game's redraw never ran after our dress |
| 2 (qaa03) | 2026-12-25 | `/cine debug themeart 7` | nothing new | The test's fault: it called the game's UpdateArt and set bar values from our code, which tainted the game's health checks (22 errors) and stopped it after one shot. Now only the redraw's two changes to the look, no values set |
| 3 (qb4ef) | 2026-12-26 | `/cine debug themeart 7 8` | Q5, Q6, Q7, the tooltip | Q8 on the frames, the test's fault: the user's own look on the Unit Frames (`styleThemeReachUnit` off, a cut shape) kept the theme off them. The test now sets it and stops if the shape isn't the theme's |
| 4 (q6ce0) | 2026-12-26 | `/cine debug themeart 7 8` | Q10, Q11 | Q8: a bug of ours. A 1920x1200 screen has the game's small sheets; the sign was turned down and drawn anyway, an error, the big frames undressed. Also Edit Mode's blue of other frames lay over them: all cleared now |
| 5 (q6ec2) | 2026-12-26 | `/cine debug themeart 8` | Q8: 20 pass, no errors | Q9: needs an elite target |

## Read in the code after run 1
- UpdateArt runs on GROUP_ROSTER_UPDATE, PLAYER_ENTERING_WORLD, UNIT_CONNECTION and vehicles (PartyMemberFrame.lua OnEvent). It sets the health fill by the texture's own SetAtlas, which our SetStatusBarTexture hook can't hear, and moves the power bar.
- We dress again on GROUP_ROSTER_UPDATE, not on UNIT_CONNECTION; FitBars does nothing in a fight.
- Run 2 all right: it needs real members (a group, a fight, a mana and a rage user).
- The green ring behind our portraits, its lower edge a line under the name, in every theme: the game's debuff color (PartyMemberOverlay.Status, Shared/PartyMemberFrame.lua UpdateAuras), drawn for its own frame's shape. Edit Mode's sample debuff shows it; in play, a debuff does. Not fitted to ours.

## Reevaluation before run 4
- Broke: that picking a theme in the test dresses the Unit Frames; a page with its own look is left alone.
- Unknown: Q8 on the frames (window, sign, timber rows, 70 / 100 / 130 %), the connector gone at 70 %, Q9 the elite dragon; and, once the fix is OK'd, that the bars stay right after the game's redraw. When in play the player's redraw comes (offline and back, or a roster change in a fight) is read from the game's code, not seen.
- Covers: step 8 the frames at three sizes; step 7 the fix, by the game's redraw and nothing after it. Not covered: Q9 (needs an elite target), a real group in a fight.
