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

## Runs
| Run | Date | What | Result | Not covered |
|---|---|---|---|---|
| 1 | 2026-12-29 | themestwo sets, forever (q23df, level 45 druid, 3440x1440) | 20 pass, 0 fail, errors +0, all 11 shots looked at. Four faults only the shots showed, fixed: Minimap "My own" as the page opened (it read what the look last found), Jaina with no face (an icon Forever hasn't), Hogger staying in the picture, bar 1's left end on Varian | The fixes in game; Q7, Q8 |
