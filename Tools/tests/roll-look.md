# Roll Vision's Classic card: test ledger
Goal: the roll cards in Emote Vision's Classic look, with the game's loot roll art
Code: Visions/RollWindow.lua, Visions/RollPage.lua, Dev/RollLookTest.lua; offline Tools/offline/rolllooks.lua, rollpage.lua; plan Tools/roll-vision-art-plan.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the lootroll-* and loottoast-itemborder-* atlases exist? | forever | YES, all nine | run 1 (q8a60) |
| Q2 | Do the parchment, rim and tray draw under the card's words, not over them? | forever | YES | runs 1 and 2 shots |
| Q3 | Does the cast bar sit clear of the words and rows, at text 100% and 140%? | forever | YES, text 100% and 140% (small card gaps 5 / 7) | run 3 (q2706) |
| Q4 | Is the Plain card as it was? | forever | YES | run 2 (q336e) |
| Q5 | Retail | retail | not run | |
| Q6 | Ticking Classic / Plain on the Style tab: preview and cards change, no error? | forever | YES, preview follows each tick, no errors (fixed 2026-12-21) | run 4 (q40c4); found by the user's log 11:01 |

| Q7 | Does the popup-style card draw right in game, under a popup and after it? | forever | YES, under a stand-in popup (277x67, not the game's own: that needs a real drop); gap 3, both text sizes, Plain unchanged | run 9 (qb2b4) |
| Q8 | Does the solid iron draw inside the card, with the boxes thinned over it? | forever | YES, solid against the world; the grain shows through the boxes | run 10 (q20ea), shot opened |

## Reevaluation before run 4
- Broke: that setting rollLook and calling RefreshRollStyle (the test, the offline check) is what a player does. Ticking the box draws the preview first.
- Unknown: only Q6 (Q1-Q4 settled; Q5 Retail not asked for).
- Covers: step "switch" ticks the real boxes three times and reads the preview's cards; errors counted by the kit. Retail: not covered.

## Reevaluation before run 10
- Broke: the popup's own inside under the popup's boxes was two see-through layers (black boxes, a clear card); run 9's shots had a backing behind, so it didn't show.
- Unknown: Q8 only, and how the user likes the shade. A real drop beside the game's popup and Retail stay open (not asked for).
- Covers: step "iron" reads the texture and box alpha and shoots against the world, no backing.

## Reevaluation before run 13
- Broke: nothing in the card; the menu was rebuilt (2026-12-21): both tabs, Try it, Move, Edit Mode, picture tiles.
- Unknown: Q9 do the new controls work and sit clear in game; Q10 does Try it show over the settings and keep going; Q11 does Move place the cards by each side and keep a real drag; Q12 does Edit Mode show and hide them. Not covered: the gamepad cursor on the new buttons, Retail, a real drop.
- Covers: step "tiles" Q9 (Style), "vision" Q9 and Q10, "move" Q11, "editmode" Q12. Proven card steps are left out.

## Reevaluation before run 16
- Broke: nothing new; the user picked the cast bar timer (2026-12-21) before Try it's confirm ran, so run 15 was taken off the queue unrun.
- Unknown: Q10 (Try it after its fix); Q13 does the cast bar draw right in game, clear of the list box, red near the end. Not covered: Retail, a real drop, the gamepad cursor on the new buttons.
- Covers: step "vision" Q10 (first roll window after the /reload), step "timer" Q13. Both hands off.
- Added after run 15: both tabs were rebuilt to the approved mock (runs 13-15 tested the controls, never the look against the mock). Q14: do the two tabs look like the mock in game, scroll, and keep their controls working (switches, ..., Try it, Move, the two pictures, the Font list). Steps "tiles", "vision", "timer"; hands off. Not covered: Retail, gamepad cursor.

## Reevaluation before run 19
- Broke: nothing in the code that runs; the user changed the layout after run 18 (2026-12-21): the preview moves to the page's top, one card, "Vision" renamed "Settings".
- Unknown: Q16 does the page in game stand as the mock 6 (preview on top, Settings | Style under it, sub-tabs, rows), clear of everything; does the one-card preview show a card whole (Party and Raid) and the red bar near the end.
- Covers: steps "vision" (preview above the tabs, Raid and Cards tabs, the timer bar step) and "tiles" (Style, one card). Hands off. Not covered: Retail, gamepad cursor, a real drop.

## Reevaluation before run 21
- Broke: nothing; the user asked for the one-page style (2026-12-25): the two tabs are one page (Visions/RollPage.lua), Try it and the two style pictures gone, the picture one card that follows the row open.
- Unknown: Q17 does the page stand clear in game with real letters and art, the card whole in the picture at each quality, Raid, both looks; Q18 does its roll play and what does a frame cost; Q19 does Move work from the page.
- Covers: step "page", hands off, both clients. Settings, rules and the update: offline (rollpage.lua, rolllooks.lua). Not covered: gamepad cursor, a real drop.

## Plan tree
An atlas missing -> the card falls back to Plain: take that atlas's name from the log. Drawn over the words -> the art child's frame level. Overlaps -> the offsets (CLASSIC_X, the track's top, the rows' top).

## Runs
| Run | Date | Command | Answered | Still open, and why |
|-----|------|---------|----------|---------------------|
| 1 (q8a60) | 2026-12-21 | rolllook | Q1; Q2 and Q3 in the previews | Q3 live, Q4: no card came up, the test didn't set outsideCineRoll with CineMode off (fixed; offline 0 cards without it, 3 with) |
| 2 (q336e) | 2026-12-21 | rolllook | Q2, Q4, the bar of Q3 | the 140% tray fix, to confirm; its border FAILs were the test asking before your pick |
| 3 (q2706) | 2026-12-21 | rolllook | Q3; 12 pass, 0 fail, no errors | Q5 Retail: not asked for |
| 4 (q40c4) | 2026-12-21 | rolllook (switch only) | Q6; 3 pass, 0 fail, no errors | Q5 Retail: not asked for |

| 16 (qb510) | 2026-12-21 | rolllook tiles vision timer | Q10, Q13, Q14: 26 pass, 0 fail, no errors, 10 shots opened: both tabs as the mock, Try it over the settings, red bar | a real drop beside the game's own popup; Q5 Retail; gamepad cursor |

| 17 (q4522) | 2026-12-21 | rolllook tiles vision | Q15: black panels, Party/Raid/Cards and Card/Rows/Text tabs as the mock; 26 pass, 0 fail, no errors, 11 shots opened | Card tiles small, top-aligned in their tile |
| 18 (q68ce) | 2026-12-21 | rolllook tiles | Q15b: tiles fill their tiles (scale 0.62); 9 pass, 0 fail, no errors, shots opened | a real drop beside the game's own popup; Q5 Retail |
| 19 (q9588) | 2026-12-21 | rolllook tiles vision | Q16: the page stands as mock 6 (preview on top, Settings and Style under it); 22 pass, 5 fail: Move under the preview's status text (real, hidden now), 3 tile counts and a scroll check from the old layout (test) | the 5 fails, fixed
| 20 (q48f2) | 2026-12-21 | rolllook tiles vision | Q16: 0 fail, no errors; Settings, Raid, Cards, Style Card, Rows, Text shots opened | Retail; gamepad cursor; a real drop beside the game's own popup |
| 21 (q339e) | 2026-12-25 | rolllook page timer | Retail: Q5, Q17, Q18 (0.020 ms a frame), Q19 YES; 33 pass, 0 fail, no errors, 12 shots opened. Forever: the same, 33 pass, 0 fail, no errors, 12 shots opened | More's rows are under the window's edge in its shot (offline: clear); gamepad cursor; a real drop |

## Reevaluation before run 7
- Broke: the mock copied today's card once, then the card moved on during the shot's 1.5 s settle (run 6: no winner, no roll, "Rolling"); the small card's red status style was never put back.
- Unknown: only how the proposed card looks in the three states, for the user to judge. No game fact is open.
- Covers: the one "mock" step shoots all three states; the mock now follows today's card until each screenshot. It can't judge the look: that's the user's call.
| 5-8 (qf109, q928c, q2766, q88e4) | 2026-12-21 | rollmock | design mocks, for the user to judge; B picked | run 5 wasted (setup) |
| 9 (qb2b4) | 2026-12-21 | rolllook | Q7; 18 pass, 0 fail, no errors, 14 shots opened | a real drop beside the game's own popup; Q5 Retail |
| 10 (q20ea) | 2026-12-21 | rolllook (iron only) | Q8; 2 pass, 0 fail, no errors | a real drop beside the game's own popup; Q5 Retail |
| 11 | 2026-12-21 | rolllook (q89c2) | 14 pass: Classic shows icon and name while choosing, under the popup too; words clear at 100% and 140% | The stand-in popup was not the game's: no quality-colored rim, bar 271 wide (GroupLootFrame.xml: 190; .lua SetupItemDisplay tints Border) |
| 12 | 2026-12-21 | rolllook (qeb7f) | 3 pass, 0 fail, no errors: the edge tinted the epic's purple, card and popup copy match, both shots opened | a real drop beside the game's own popup; Q5 Retail |
| 13 (qaebf) | 2026-12-21 | rolllook (menu) | Q9, Q11, Q12 YES (22 pass). Q10: cards over the settings, but the hold ended during the start (no Stop, no repeat) | Q10: what ends the hold isn't in the code paths read; run 14 logs every caller |
| 14 (q4fdc) | 2026-12-21 | rolllook (vision) | Q10 cause: CreateWindow's own Hide ran OnHide and ended the first Try it after a reload (9 pass, 4 fail) | Fixed (OnHide set after that Hide); run 15 confirms |
| 15 (qa0f4) | 2026-12-21 | rolllook (vision, timer) | Q10 YES, Q13 YES: 16 pass, 0 fail, no errors, 5 shots opened; red bar in the preview shot | The live-window shot was taken after its roll ended (bar gone): the verdicts read it before. Retail, a real drop |
