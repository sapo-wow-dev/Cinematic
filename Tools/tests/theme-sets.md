# The Style page's sets (The game's, Class, Basic): test ledger
Goal: three cards on the Style page; Class and Basic open the theme builder, where a theme is picked and its parts go on and off.
Code: Dev/ClassSet.lua, Dev/StyleBuilder.lua, Style/StylePage.lua (P.sets), Dev/ThemesTwo*.lua. Plan: Tools/theme-sets-plan.md.
Offline: Tools/offline/stylepage.lua (the page), Tools/offline/themestwo.lua (each part, the rules, standing still, a fight), both clients.
In game: `themestwo sets` (one click: target and focus yourself).

## Questions
| Q | Question | Client | Answer | Run |
|---|---|---|---|---|
| Q1 | The three cards and both builders as the mock, no words cut? | forever | YES | q23df |
| Q2 | Player, Target & Focus, Minimap, Cast Bar, Action Bars: each off and on again by its line, on the real frames? | forever | YES (the page read "My own" for Minimap as it opened: fixed) | q23df |
| Q3 | The picture's game parts (a part off): the game's minimap ring, cast bar and bar ends drawn right? | forever | Minimap ring YES; cast bar and bar ends off not in a shot | q23df |
| Q4 | Animation off: every moving piece whole, on its first picture? | forever | YES (Druid) | q23df |
| Q5 | How long do the first click on Class and the strip's nine classes take? | forever | 92.5 ms once, 13.2 ms once | q23df |
| Q6 | Basic, then The game's: nothing of the class left on? | forever | YES | q23df |
| Q7 | Pet and Party on real frames, Other Players and Rares & Elites on a real target | forever | offline YES; needs a pet, a group, another player | - |
| Q8 | All of it on Retail | retail | offline YES | - |
| Q9 | Theme Look (Auto, HD, SD): its buttons fit their row, clear of the name? | forever | YES (the name was cut in qdc65: narrower buttons) | qe627 |
| Q10 | The Shaman in HD and in SD, by the buttons: your frame, the target's, map ring, zone, cast bar and bar ends all change, and look even side by side? | forever | YES, all of it, even in both | qdc65 shots |
| Q11 | Auto on Forever: as Character Models says, known only after login (SETTINGS_LOADED)? | forever | HD on High Definition: YES. On Standard: offline YES | qdc65 |
| Q12 | The Shaman's shoulders (the user, 2026-12-29: "shoulders arent animated"): lava that sinks to an ember and glows bottom to top every 4 s, rocks three times as far (6 pixels): as the approved preview, on your real frame, in HD and SD, no edge round the lava's picture? | forever | YES at every held moment, HD and SD, no edge; how it feels in play is the user's | qe627 shots |
| Q13 | The empty part of the health and power bars see-through as the game's (the user, 2026-12-29; measured on their picture: black at half), the numbers readable on it, nothing of the game's own frame showing behind? | forever | YES on yours: the ground shows through, the numbers read, nothing behind | qe627 shots |
| Q14 | The Shaman's map ring at 14 points (the user, 2026-12-29: "make the minimap art thinner"; it was 25, the game's is about 10), round and square: on the map's edge, nothing of the game's ring showing, clear of the zone's panel, the dial and the count? | forever | YES: round in HD and SD, square in HD (square SD: the picture looked at, not in game) | q59b5 shots |
| Q15 | Rare, rare elite and elite frames in SD with an SD class, HD beside one that has none? | forever | YES: SD beside the SD Shaman; HD beside a class with none: offline YES | q59b5 shots |
| Q16 | The Shaman's frame without the hammer (the user, 2026-12-29), its name in the longer strip, in HD and SD; every small frame's emblem at 70% ("too big")? | forever | YES, both | q24b3 shots |
| Q17 | A bar beside bar 1 (the Cinematic layout's bar 3): the bar ends at the row's two ends, not on its buttons (the user, 2026-12-29), also after CineMode hid the bars? | forever | YES, CineMode on and off too; a bar shrunk away: offline YES (at 4 s in CineMode both bars were still at full scale) | qc8e7 shots |
| Q18 | The Druid as the Shaman: its repainted target frame, its thin map ring (14 points, the wood was 20) round and square, its whole set in HD and SD by the buttons, every moving piece with its SD picture (the user, 2026-12-29: "Add them")? | forever | YES, at 1920x1200 (it takes the smallest HD files there); the bigger HD target file a 3440x1440 screen takes: open | qbd5a |
| Q26 | The Warrior as the Shaman: its sword a straight blade, its target frame from its own rails with the axe at the end, its thin map ring round and square, the cast bar's and zone's plates in its red, its whole set in HD and SD by the buttons, the fire with its SD picture (the user, 2026-12-29: "C2", "Yes, all three", "A, the axe")? | forever | YES, at 1920x1200 (it takes the smallest HD files there) | q03f1 |

## Runs
| Run | Date | What | Result | Not covered |
|---|---|---|---|---|
| 1 | 2026-12-29 | themestwo sets, forever (q23df, level 45 druid, 3440x1440) | 20 pass, 0 fail, errors +0, all 11 shots looked at. Four faults only the shots showed, fixed: Minimap "My own" as the page opened (it read what the look last found), Jaina with no face (an icon Forever hasn't), Hogger staying in the picture, bar 1's left end on Varian | The fixes in game; Q7, Q8 |
| 2 | 2026-12-29 | themestwo themelook, forever (qdc65, level 25 shaman, 3440x1440) | 9 pass, 0 fail, errors +0, all 4 shots looked at. The shots showed the row's name cut, which no check read: fixed, and the test reads it now | The fix in game; Auto on Standard Definition; a real pet and party in SD |
| 3 | 2026-12-29 | themestwo shamanmoves themelook, forever (qe627, level 7 warrior, 3440x1440) | 19 pass, 0 fail, errors +0, all 9 shots looked at: Q9, Q12, Q13 | A real fight, Retail, Auto on Standard Definition, a real pet and party |
| 4 | 2026-12-29 | themestwo themelook squaremap, forever (q59b5, level 7 warrior, 3440x1440) | 24 pass, 0 fail, errors +0, all 16 shots looked at: Q14, Q15 | A real rare or elite (the dragons were put on yourself), square in SD, Retail |
| 5 | 2026-12-29 | themestwo themelook littles, forever (q24b3, the same character) | 18 pass, 0 fail, errors +0, the frame, the small frames and both whole-screen shots looked at: Q16 | Its shots showed Q17; Retail |
| 6 | 2026-12-29 | themestwo barrow, forever (qc8e7, Retail Inspired layout) | 6 pass, 0 fail, errors +0, both shots looked at: Q17; the look put on again 0.093 ms | A bar shrunk away by CineMode, Retail |
| 7 | 2026-12-29 | themestwo druidlook squaremap, forever (qbd5a, level 45 druid, 1920x1200) | 25 pass, 0 fail, errors +0, all 16 shots looked at: Q18; a click on HD, SD or Auto 7 to 11 ms | The HD target file for 3440x1440, a real pet and party, square in SD, a fight, Retail |
| 9 | 2026-12-29 | themestwo warriorlook, forever (q03f1, level 7 mage, 1920x1200) | 18 pass, 0 fail, errors +0, all 12 shots looked at: the Warrior in HD and SD, round and square map; a click on HD, SD or Auto 7 to 8 ms | The bigger HD files of a 3440x1440 screen, a real pet and party, a fight, Retail |

## Reevaluation before run 37
- Broke: the first motion was judged in an enlarged preview: its rocks rose 10 pixels of the painting, under 2 on the screen, and the shoulders had no motion of their own. No run measured how far a piece goes on the screen.
- Unknown: Q12; Q13; Q9's fix (the row's name no longer cut); SD on the moving pieces that are new.
- Covers: shamanmoves holds the frame at 0.1, 1.9 and 4.4 s in HD (lava bright, dark, rising; the rocks high and low) and about 3.4 s in SD: Q12, then 40% health and no power over the world: Q13. themelook: Q9. Not covered: how it feels in play (the user's eye), a real fight, Retail, Auto on Standard Definition.

## Reevaluation before run 40
- Broke: every run of the bar ends judged them by bar 1 alone, though the shots had bar 3 beside it and the right end on its buttons; no verdict looked at the neighbors.
- Unknown: Q17: the ends round a row of bars, after a fade too (bars shrink to 1% then), and what re-placing costs.
- Covers: barrow reads the row's end off the buttons themselves, before CineMode and after it hid and brought back the bars, with a shot each, and times the look. It can't cover: a bar switched on or off by hand (offline YES), a fight, Retail.
