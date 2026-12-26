# Every Style page, every control: test ledger
Goal: no control on the eleven one-page Style pages that does nothing, shows nothing, or can't be undone, without the user trying them by hand.
Code: Style/RowKit.lua and the eleven pages. Checks: Tools/offline/stylewalk.lua (.py), switchreload.lua's follows, Dev/StyleWalkTest.lua.

## Known offline
- stylewalk.lua: every view of a page found by clicking; each choice saves, moves the picture, Undo puts back settings and picture; `keys`: every setting of the page has a control. What's meant: stylewalk-known.lua, with why.
- switchreload.lua follows: the game's frames on the bench change with a choice and go back with Undo.
- stylewalkkit.lua: the game test's eleven steps finish and leave the settings as they were.
- Found and fixed: Nameplate Style's position rows had no Undo button (named without the page); a druid's second mana bar left its own page's picture once a mana color was picked; Name Style's Outline color was there with no outline to color.

- Run 1's finds, fixed: retail's plate picture took no Height, Width, name Opacity, Far away or hidden part (the walk finds them too, B174); the raid picture's Background opacity (B173); a plate's Fades to taken off left white (B175); unit frame fonts not going back on retail (B176); an outlined tooltip word cut in two (B177).
- The walk clicks the lists' own switches since run 1; the lab knows a texture's opacity and its color's are one.

- Since run 2: a clicked color or choice must show as picked, offline and in the game (the cast colors had been excused as the lab's limit).

- Before run 4 (reevaluation): three runs each found real bugs, and each blind spot was the test's reading, not its reach. So run 4 is only the two pages that failed, now hearing the color each bar is given, waiting for eased colors, and holding every view's put-back against the page's start.

## Open questions
| # | Question | Run |
|---|----------|-----|
| Q1 | Does each control move the page's picture in the game? | every step |
| Q2 | Do the game's own frames on screen follow, and go back with Undo? | every step |
| Q3 | Does each view look right with all of it changed (shots)? | every step |
| Q4 | Retail: do the name's font and the bar numbers go back now (ns.FontObjectBack)? | unit |
| Q5 | Does a pixel width's box say its number ("240 px", not "0 px")? | personal |
| Q6 | Retail: does a plate keep its size and color after Undo, or was run 1 measuring the last view's? | plate |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q5181 | 2026-12-25 | all eleven, both | Q3 (shots read: raid opacity, retail's plate picture, "Thral/l", "0 px"). Q2: Forever clean; retail fonts, a plate's fade and size | Q1: Undo coming up, the outline and the playing cast each counted as the picture changing. Forever's Personal Resource: the game's display was off, the page covered |
| q1c03 | 2026-12-25 | all eleven, Forever (retail waiting) | Q1: yes but for nameplate Cast bar colors (a real bug, fixed). Q5: "200 p", the box too narrow (fixed). Raid opacity right | Q2: the plates were told apart by their place in the list, which changes; the bar numbers' shadow was our own font fix (retail only now) |
| q3924 | 2026-12-25 | unit plate name personal, Forever | Cast colors show as picked and go back; the box says 200 px; Name and Personal 0 wrong; plates by frame: no more list-order finds | FontObjectBack must go through another font object on Forever too (its name and number stayed ours). The shots, not the verdicts, showed health bars left white after Health bar colors: the walk read the color 0.06 s after a pick (they ease in), and Forever may read it back white |
| qd035 | 2026-12-25 | unit plate, Forever | Bar colors go back now (white at 21:37:23, green at 21:37:27); Forever reads a plate bar's color right (heard = read, 3 of 3), so "reads white" was a wrong guess. Every view's put-back clean. NOT fixed: your name's font and health number's size | Plate's 3 fails were the test's: a bar that came up mid-check, and a color not heard yet |
| q77c0 | 2026-12-25 | unit, Forever | Every way measured: after SetFont no font object brings a text's own back; over a font object of ours it does, always. So the game's texts take ns.SetGameTextFont now (unit numbers, breath, swing, XP, damage meter), pinned offline by fontback.lua | "PlayerFrame/3/1/2/r1" is a bar number, not your name |
| q15a6 | 2026-12-25 | unit, Forever | 4 pass, 0 fail: 23 choices, 0 wrong, every one followed by the real frame and back; our font and its own back on 8 spare texts | - |
| q1c03 retail | 2026-12-25 22:18 | all 11, retail | 30 pass, 2 fail, 72 shots opened. Fonts, bar colors, plates, cast note right. The one fail was the test's: a name's size reads secret beside a health number. **The test left the player's Edit Mode minimap at 200%** (run 1 had left it at 50%; 100% on Dec 10 by the saved layout file) | "all put back" covered only our settings, not Edit Mode's; it was logged, not failed |
| q635b | 2026-12-25 22:28 | minimap, retail | 4 pass, 0 fail: Edit Mode size back to 100%, and the walk leaves Edit Mode and the game's settings as they were | - |

## Reevaluation before run 4
- Broke: that a verdict alone tells whether a frame went back. The walk read plate colors 0.06 s after a pick, while they ease in, and trusted GetStatusBarColor on Forever; its shots showed the white bars, its verdicts didn't. And that handing a text its own font object works on Forever (guessed from run 2's shadow, not proven).
- Unknown: Do unit names and bar numbers get their own font, size and shadow back on Forever? Do health bars get their own color back after a kind's color, after Fades to, and after both at once? Is anything on a plate left changed after a view is put back (the bars 28 high for 20 at Name's start)? Does Forever read a plate bar's color back white? What is the one piece that came up on a plate at Crowd control's Friends? Do retail's fonts and plates go back (q1c03, waiting)?
- Covers: all but the last. Step unit: the fonts. Step plate: colors heard as given, each view's put-back held against the page's start, heard and read colors logged side by side, the odd piece printed at 300 letters. Retail is q1c03's own run, waiting, with the same new test.

## Before run 5
- Broke: two guesses in a row at how a text gets its font back. Now measured: every way on spare texts over SetFont, a font object and SetTextHeight, and the shipped code checks its own result and logs the way that worked.
- Covers: step unit alone (about 30 s). Retail is q1c03's.

## Before run 6
- Settled: how a font comes back (run 5). Covers: the same two bar numbers on the real frame, and the shipped pair on 4 fonts. Step unit alone.

## Reevaluation before run 7
- Broke: that putting CinematicDB back puts everything back. The minimap page's Size row writes the game's own Edit Mode layout, which the test never kept.
- Unknown: does the game take the 100% back at once on retail? Does the walk now leave Edit Mode's Size and Header Underneath and the plate and combat text CVars as they were?
- Settled: all 11 pages on both clients (q1c03, q15a6). Not to be run again whole.
- Covers: retail's minimap page alone: the player's Edit Mode size back to 100%, then the page walked with Edit Mode's settings and the game's CVars kept, put back and checked.
- Offline first: stylewalkkit.lua step 7 with a stand-in Edit Mode, from 120% and 200%; without the put-back it fails (50).
