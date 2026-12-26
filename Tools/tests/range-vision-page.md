# Range Vision, one page: test ledger
Goal: one page, icons and Distance on three places, a set range, better arrivals and the new looks (Tools/range-vision-menu-plan.md).
Code: Visions/RangePage.lua, RangeStage.lua, RangeArrive.lua, RangeMarks.lua, RangeYards.lua, RangeHint.lua, RangeLooks.lua.
Test: Dev/RangeHintTest.lua, steps onepage, newlooks, walkin. Offline: Tools/offline/rangepage.lua, rangemotion.lua, rangepagekeep.lua, rangerowskit.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| P1 | The page as the approved mock: each place, nothing over a control | forever | part: home and controls fine; the place pictures were shot after the enemy came in, so not seen out of range | onepage |
| P2 | The game's own art in its tiles and looks: gold brackets, beam, ready glow | forever | part: beam good; gold brackets and Cone break into dots in their tiles | onepage, newlooks |
| P3 | New looks on a real enemy: cone, claws, icon and Distance at all three places | forever | part: icon and Distance at all three places, Cone (thin); Distance and icon touch the name on the plate; claws not seen | newlooks |
| P4 | The new arrivals as they come into range (corner turn, letterbox line, reticle lock) | forever | part: reticle, brackets seen shutting; vignette never drew, so not its arrival | newlooks |
| P5 | Distance counts down over a real walk in, 45 yd too, and still answers in a fight | forever | YES: over 40 yd to under 5, 41 reads in the fight, 1 blank | walkin |
| P6 | A set range (20 yd) flips where the distance does | forever | YES: 140 of 140 reads agree at 20 yd | walkin |
| P7 | P1, P3, P5, P6 | retail | open | the same steps, from past 45 yd |
| P8 | Position (2026-12-25): icon and distance on every side of the target frame and nameplate, clear of the bars, the name and the level box | both | YES, every side opened; not judged: Below beside buffs (neither target had any) | q3dd3 |
| P10 | Retail: the marks right over a name inside the bar, not a bar too high | retail | NO at q3dd3: the fix asked the name for its point, which the game refuses (rule forever.plate.name-restricted). Now from NamePlateSetupOptions.unitNameAnchorStyle and our Name in bar: YES, lift 0, the icon right over the bar | qce10 |
| P11 | Out of range again as a look comes in: its flash fades, not cut | both | YES: biggest drop a frame 0.18 | q3dd3 |
| P12 | Under you's Left / right and Up / down (2026-12-25): the real sliders move the mark; a drop in Edit Mode moves the sliders | both | YES on both (qd730, 2026-12-25: 3 pass, 0 errors each) | spotsliders |
| P9 | The page's picture: room around the target frame, its marks can be dragged | both | YES, handle up on both pages; a real hand not tried (offline: rangepage.lua) | q3dd3 |

## Plan tree
- P1 or P2 a wrong picture: the art's atlas or its cut fixed, the lab's stand-in with it; only that step again.
- P3 icon or Distance missing at the target frame: its frame made while a fight held it (BoxOf): a step out of a fight.
- P5 blank reads: an item's data not in yet; the longest gap is logged. 45 yd never seen: the stop goes on that client.
- P6 disagrees: the row and the distance ask at different moments; the reads either side are allowed 5%.

- P8 a side covers something: that side's offset only (FRAME_AT, PlatePlace in Visions/RangeMarks.lua). Buffs' place can't be read
  (rule forever.targetframe.aura-container-place-secret): Below sits under the portrait, beside them; Target of Target on: lower.
  Every side in one run, one shot each, so one fix settles all of them.

## Reevaluation before run 7
- Broke: nothing in the last build; run 6 answered all of P1-P7. This is a new part (Position, asked for after it) plus two fixes
  made after run 6 and never seen in game.
- Unknown: does each side stay clear of the bars, the name, the level box, the portrait and the cast bar (P8)? Does Below clear
  Target of Target? Is the picture's icon draggable (P9)? On retail, do the marks now sit right over a name inside the bar (P10)?
  Does a flash fade when you step back out as it comes in (P11)?
- Covers: all of it in the one step, spots: a shot a side with both places up (P8, P10: "above" on retail), the page (P9), the
  three plate looks stepped back out of (P11). Not covered: Target of Target in the state it isn't in (its CVar is logged), the drag
  by a real hand (offline: rangepage.lua drives it), buffs beside Below unless the target has some.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q1a6a Forever (22 pass, 0 errors) | P5, P6; P1-P4 in part | Vignette: edges equally bright with it on and off (cause open). Claws: 0.75 s long and gone before the paced shot, and no check of its own. Place pictures: the shot waits 1.5 s, the bear walks in. Retail (22 pass, 0 errors, log rangeHintTestLog): P5, P6 yes (200 of 202 reads, over 45 yd to 5-8, 6 blanks); vignette missing there too, Beacon empty (its ring art isn't on retail) |
| 2 | 2026-12-25 | q8596 Forever (31 pass, 0 errors), every shot opened | P1, P2, P3, P4 YES: vignette and its breath drawn, Claws mid swipe, Cone, gold brackets' tile, gap over the name, place pictures out of range, arrivals | nothing: retail 31 pass, 0 errors, vignette, Claws, Cone and Beacon's arrow drawn (P7 YES) |
| 3 | 2026-12-25 | q3dd3 Forever and retail, spots (23 pass each, 0 errors), every shot opened | P8, P9, P11 | P10: the retail fix never worked. The rule was in Tools/engine before it was written and wasn't looked up; the offline stand-in answered GetPoint, so its check passed. The check now refuses it as the game does, and a step of its own (nameinbar) judges the lift in numbers |
| 4 | 2026-12-25 | qce10 retail, nameinbar (3 pass, 0 errors), its shot opened | P10 | nothing |

After run 2: on retail the marks sat a bar too high, on the next plate: the name is inside the bar there. The first fix failed (run 3, P10).
