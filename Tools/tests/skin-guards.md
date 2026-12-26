# Our looks beside other skinning addons: test ledger
Goal: one addon dresses the buttons at a time; Recolor gives the game's colors back; what a fight held back is done after it.
Code: Style/ActionBarStyle.lua, ActionBarPage.lua, InterfaceRecolor.lua, MinimapStyle.lua, PersonalStyle.lua, TooltipStyle.lua, Support/FlareUI.lua
Test: /cine debug skinguards (Dev/ActionBarStylePageTest.lua). Cards: Tools/audits/2026-12-26-{bars-skinned-by,recolor-put-back,style-after-fight,tooltip-locked}.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Masque marks each button it skins (`_MSQ_CFG.Enabled`), off with its group? | forever | YES, and off with its group | run 2 masque |
| Q2 | Masque's group turned on again while our look is up: does its look come back whole? | forever | YES in the shots: same frames before and after | run 2 masque (shot) |
| Q3 | With FlareUI's own bars, does our look stand aside, with no pick offered? | forever | YES | run 2 flare |
| Q8 | FlareUI's frames on the game's own buttons, each pick | forever | offline only: needs the Gamepad UI or another bar addon | |
| Q4 | Recolor off: is any piece left another color than the game's? | forever | NO: 260 tinted, 0 left white or another color | run 1 colors |
| Q5 | The zone name moved in a fight: done as it ends? | forever | YES, waits in the fight, inside 0.6 s after it | run 2 fight |
| Q6 | Which tooltips the game locks? | both | unknown: none known to come up on demand, pinned offline only | |
| Q7 | A druid's second mana bar held back in a fight | forever | offline only: needs a druid | |

## Plan tree
Q2 no -> ask Masque to skin the button again once ours is off. Q3 no -> the shot says whose part stays. Q4 no -> the log names the piece.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (session run 6) q7929 | 2026-12-26 | skinguards | Q4; FlareUI builds bars of its own and hides the game's (its ActionBarsOwn.lua), so a pick of Ours could not work there: fixed | Q1 Q2 Q3 Q5: FlareUI's saved profile already had its bars and minimap on, so our looks stood aside |
| 2 (session run 7) q2223 | 2026-12-26 | skinguards | Q1 Q2 Q3 Q5: 12 pass, 0 fail, 0 errors, all six shots looked at | Q6 Q7 Q8: can't be had on this character |

## Reevaluation before run 7
- Broke: that FlareUI's modules are off as on a fresh install. Its saved profile had them on, and its bars are its own, not the game's buttons.
- Unknown: Q1 Q2 (Masque's group off and on again), Q3 (aside for FlareUI's own bars), Q5 (a minimap change made in a fight). Q6 Q7 Q8 can't be had on this character.
- Covers: flare answers Q3 on its bars as saved; flareoff turns its bars and minimap off (a Reload), then masque answers Q1 Q2 and fight Q5. Each step first checks our look can show and names who holds it if not. colors and tooltip are proven, left out.
