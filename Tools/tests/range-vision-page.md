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
| P13 | Under you with two spell icons (a player's shot, 2026-12-28): the second as big as the first, a gap between at 150% and 300% | forever | YES: 36 and 36, 72 and 72, 4 px between | q65c2 |
| P14 | A text of ours hung on the game's DebuffListFrame (its top) and the bar (left, right): allowed, in a fight too, and does it ride up as a debuff lands? | forever | YES, all three (row 0.8 high empty, 31.7 with a debuff). But Crowd control Center (Plates/PlateLayout.lua) draws its icons bigger than the row: they reach the text, so it needs that much more height | q5f2d |
| P15 | Target dropped: Under you's first icon fades with its own picture, no question mark (the user's video, 2026-12-28) | forever | YES: 15 looks as it faded, its own picture; offline the old code draws the question mark | q5f2d |
| P16 | Both icons flash as you come into range, nothing left when you step back out mid flash (a player's shot, 2026-12-28) | forever | YES, both icons; nothing left 0.6 s after stepping out | q5f2d |
| P17 | A flipbook burst stopped at 0.28 s with SetAlpha(0): does it stay on screen (the shot shows its picture 12 of 30 on a red icon)? | forever | NO: gone both ways. So why the player saw it is NOT known; 25,000 random steps offline on the old code never had sparks on a red icon; v2.1.75-78 have the same code. Next: ask if it stayed or was a blink, and for a /cine log | q5f2d |
| P18 | The icon and distance clear of the plate's own icons (built 2026-12-28): Above over the debuffs and centered crowd control, Right past crowd control, Left past marker, elite mark and buffs; with none up where they were | forever | YES: Above moves up by itself as a debuff and a root land, with Name in bar and with the game's layout; Left clear. Right hangs past the crowd control row, its room left free, but the root's icon itself wasn't there in the shot (still in the debuffs' row, the layout switched a moment before). Left past real buffs not seen (none up) | q9251, q0c35 |
| P19 | P18 on retail, and a stunned player's icon on the right | retail | open; offline only | platerows on retail; a stunned player in a duel |
| P20 | The audit's 14 fixes (2026-12-28): the beacon and arrows really hang past the game's own rows and follow the Layout tab; an icon holds still through a real fade; Below clears the cast bar; claws, arrivals, edge color, off and on, flash and red as built | forever | YES but the Layout tab (its switch was off in that game; proven offline through its real code, rangelayoutreal.lua). The edge's own school color matched, but both rows had the same color there: told apart offline only | q508f |
| P21 | Three icons under you (a player, 2026-12-29): the same border and background, 3 px between any two, the row's middle on the spot, sliding together as the middle one goes | forever | YES: 3.0 between any two, the middle 0.0 off the spot, three up and two; the same border and panel on each, seen in the shots | qd779 |
| P22 | Flash in range off: no glow coming in; the slider's box moves it 0.1% a wheel step and the slider follows | forever | YES: no glow; one wheel step 12.0 to 12.1, the slider with it | qa494 |
| P23 | The page's picture of three icons under you: all as big (the first was drawn at 0.7 of the others, which lay on it: seen in qa494's shot, there before this change) | forever | YES: 26.9 and 26.9, side by side in the shot | qd779 |
| P24 | The game closed by itself at the /reload after qa494 (2026-12-29 07:58:59, no crash report): is it the typing boxes, the page's picture with three icons, or the three icons under you? | forever | NONE of them alone (11 pass, a clean /reload after each), nor the picture and the icons together (qd779, then a clean /reload). Cause not known, not seen again: a one-off unless it returns. Not tried: the typing boxes, Edit Mode's sample and the icons all in one load, as in qa494 | qc333, qd779 |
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
| 5 | 2026-12-28 | q65c2 Forever, twoicons (9 pass, 1 fail), its four shots opened | P13, half of P14 | P15: the test's own error (GetEffectiveAlpha on a texture). P14: its text didn't follow a switched target. Both fixed; P16, P17 are new |
| 6 | 2026-12-28 | q5f2d Forever, twoicons (14 pass, 0 errors), its six shots opened | P13-P17 | nothing for this step. Retail not run |
| 7 | 2026-12-28 | q9251 Forever, platerows (4 pass, 1 fail, 0 errors), its four shots opened | half of P18 | the user's saved layout wasn't read before queueing: it has Name in bar. Now in rangeplaterows.lua with a scan of what the pages hang parts on |
| 8 | 2026-12-28 | q0c35 Forever, platerows (6 pass, 0 errors), its five shots opened | P18 | nothing for Forever. P19 retail not run |
| 9 | 2026-12-28 | q508f Forever, auditfixes (14 pass, 1 fail, 0 errors), its four shots opened | P20 | 6: the test turned on the Layout tab but not Nameplates' style over it, so no layout applied; not run again, proven offline |
| 10 | 2026-12-29 | qa494 Forever, spotsliders and iconrow (16 pass, 0 errors), its three shots opened | P22, P21 in numbers | P21 to the eye: the step before left the settings window open over the icons. It's closed now, and the page's picture has a check of its own (P23) |
| 11 | 2026-12-29 | qd779 Forever, iconrow (14 pass, 0 errors), its three shots opened | P21, P23 | - |
| 12 | 2026-12-29 | qc333 Forever, rangereload (11 pass, 0 errors), the same game process throughout | P24 | - |
| 13 | 2026-12-29 | qc424 Forever, spotsliders and iconpick (28 pass, 0 errors), its ten shots opened | P26, P27 (the mark on the very pixel), P25 but for what the shots showed | the picture: a big icon over the nameplate cut by its top, a border side gone; the Look tab 21 px too tall; a long spell cut in its dropdown. No check looked at those; the height and the cut are pinned in rangepage.lua now |
| 14 | 2026-12-29 | q69cc Forever, iconpick (20 pass, 0 errors), its nine shots opened | P29, P30 on the real icons; the big icon whole in the picture, the spell's name whole | P28 half: a gold side still gone in the picture (0.84 of a pixel thick, between two pixels: not the snapping); a scroll bar on Look though all fits (the 16 empty under the last card) |
| 15 | 2026-12-29 | qf62f Forever, a paladin, iconpick (22 pass, 0 errors), its nine shots opened | P31: every line in the picture drawn (the thinnest 1.02 of a pixel), no scroll bar on Look (0.0 over) | nothing. Not run: retail |

After run 2: on retail the marks sat a bar too high, on the next plate: the name is inside the bar there. The first fix failed (run 3, P10).

## Reevaluation before run 4
- Broke: the plate's layout was taken as the game's; the user's has Name in bar, which hangs the debuffs on `healthBar`.
- Unknown: Above over debuffs and centered crowd control moving by itself (user's layout); Above over the name and Right past crowd control (the game's layout); retail; a stunned player's icon.
- Covers: platerows does both layouts in one go, with a debuff and a root. Not retail (P19, its own run) nor a stunned player (needs a duel; offline only).

## Reevaluation before run 9
- Broke: nothing in game; the replay did twice: the press step needed you far from the enemy, and the layout step compared the saved layout with itself (none is saved now). Both set by the test now.
- Unknown: P20. Offline has no real rows, fades or cast bar sizes.
- Covers: all 14 in one step, one pull. Not: 13's Show in itself (same rule as 3, offline), a cast bar on screen (its size is read), retail (same code, offline only).

## Reevaluation before run 13
- Broke: nothing. The page is remade from the mock the user OK'd ("build", 2026-12-29): icons picked one, a few or all, three tabs,
  positions in pixels, a look for each icon.
- Unknown: P25: does each control of the new page draw, clear of its neighbors, as in the mock (sliders, dropdowns and typing
  boxes aren't drawn in the Menu Lab)? P26: are the real icons drawn each with its own size, border, panel, one row centered on the
  spot with even gaps, and a nameplate's icon with a look of its own? P27: is the mark drawn on the very pixel the page says?
- Covers: all three in one run, iconpick and spotsliders, a shot per view. Not: a drag by a real hand on the small screen (offline:
  rangepage.lua drives it), a click on an icon in the picture (offline too), retail (same code, offline on both).

## Reevaluation before run 14
- Broke: nothing in the numbers; four flaws only the shots showed (run 13's row). The test also set the border and background behind
  the page, so they read old: it presses their own buttons now.
- Unknown: P28: in the page's picture, is every side of a border and of the picked ring drawn (thin lines off the pixel grid)? Is the
  big icon whole over the nameplate, the Look tab without a scroll bar, the spell's name whole?
- P29 (added before the run, the user's OK): a round icon's border is a ring on the icon, in the picture and on the real nameplate.
- P30 (added before the run, the user's OK): a square icon with a border and no background: all four sides show, just outside it.
- Covers: all of it in iconpick alone. Not: spotsliders (settled), retail (offline on both).

## Reevaluation before run 15
- Broke: my reading of run 13's missing side (snapping) was a guess; the pixels of the shot said 0.84 thick. Offline had no pixel
  sizes, and its texts are a little shorter than the game's, so its "fits" was too close.
- Now: lines are at least a pixel (ns.RangeLineOn; pinned for 720 to 2160 in rangehintstyle.lua), the page's end is 4, not 16, and
  offline asks for 10 to spare. The step measures both itself: the scroll range, the thinnest line.
- Unknown: P31: both, in the game. Covers: iconpick alone.

## Reevaluation before run 16
- Broke: "even gaps (1.9 1.9)" passed in runs 13-15, and the user's shot has 4 pixels then 3, the icons 43, 43 and 44 wide. The step
  measured units before the game rounds them to pixels. 3 units are 3.6 pixels there.
- Now (the user's OK, existing players too): sizes, padding, borders and gaps are whole pixels (ns.RangePixel, ns.RangeWhole), 1 apart
  by default, and a Gap slider on Position. Offline: range-gap-pixels, 324 cells of screens, scales, sides, gaps and looks, each edge
  rounded; with the rounding or the gap put back as it was, it fails.
- Unknown: P32: the gaps as drawn, 1 and 6, with a border and without, under you and on the nameplate. P33: Position with one more
  line still fits, the slider saves.
- Covers: icongaps alone, edges rounded to pixels as drawn. Not: retail (offline on both), the target frame (the same code).

## Run 16 (q02ce, Forever, 2026-12-29): stopped, 5 pass, 1 error in the step
- P33: Position fits, the slider at 6 saves 6.
- P32, counted in the shots: under you five icons of 43 pixels each, 1 apart, then 6 apart; the nameplate's three, 1 apart, even.
- The step measured a region on a nameplate, which the game refuses (nameplates-units.lua already had it: known.py before the step is
  written, not at the queue). Its shots at 6 on the nameplate and with a border never came.
- Seen in the shots: Position's small screen ignored the Gap, its own gaps 0 and 1. Fixed (whole pixels, the gap to the icons' size).

## Reevaluation before run 17
- Unknown: P34: 1 with a border under you, 6 and a border on the nameplate (from the shots). P35: the small screen follows the gap, even.
- Covers: icongaps alone, nothing on the nameplate measured by the step.

## Run 17 (q759e, Forever, 2026-12-29): 10 pass, 0 errors, all five shots opened
- P34: counted in the shots: under you 1, 6, and 1 between two borders; the nameplate 1 and 6; every row even.
- P35: the small screen follows the Gap (2 pixels at 6), even.
- Not run: retail in game, the target frame in game, a border on the nameplate's icons (offline only).

## Reevaluation before run 18
- The user, 2026-12-29: walking into range the icons fade together; on Esc or another target the first one lingers.
- Cause: the first icon is Range Hint's own mark, with its own fade (0.35 s). The others are hidden at once with no enemy, and fade
  in 0.2 s for an enemy in range. Offline on the old code: Esc and a death leave the first at 0.94 with the others gone.
- Now: beside other icons or a distance it goes as they do. Alone, and walking into range, as it was.
- Unknown: P36: in the game, Esc: the first and the others gone within 0.05 s of each other, watched each frame.
- Covers: iconsleave alone, one Esc. Not: a death, another target in range (offline only: both would need more of the user).

## Run 18 (qf8db, Forever, 2026-12-29): 1 pass, 0 errors
- P36: on Esc the first icon and the others were gone in the same frame (0.00 s and 0.00 s).
- Offline only: a death, another target in range, retail.

## Reevaluation before run 19
- The user, 2026-12-29: "sometimes the icons glow when i walk out of range somtimes they dont". Their log: in after 24 s out, hidden,
  no glow; in 0.3 s after the icons came up, kept up by their least time, a glow. Card: Tools/audits/2026-12-29-range-glow.md.
- Now one rule: the same spell, the same enemy, out to in, an icon that shows in range. Offline: range-glow, 159 cells a client, only
  the 18 declared changed.
- Unknown: P37: in the game, Always and Coming into range glow each time, Out of range never, also when still up; none going out.
- Covers: iconglow alone, the answer faked, one enemy targeted, no walking. Not: retail, the nameplate's (offline).

## Run 19 (q8d85, Forever, 2026-12-29): 3 pass, 0 errors
- P37: in after 3 s out: Always and Coming into range glowed, Out of range did not; none going out; the same back in 0.7 s later.
- The two shots came as the glow ended (a shot waits its turn): the first icon lit, another fading. The watch each 0.03 s is the proof.
  The step did not check that the second icon was still up the second time (offline does). Next time: a shot first, or none.
- Offline only: another spell, the nameplate's, retail.

## Reevaluation before run 20
- A player, 2026-12-30: "< 5 m" on the debuffs, on a version with P18's fix. The user's own shots the same day: Above clears them.
- Cause: a dragged spot never looked at the debuffs, and debuffs moved down on the Layout tab, by 1 px too, were taken as gone from
  over the bar. Which of the two the player has is not known. Card: Tools/audits/2026-12-30-range-free-spot.md (504 cells a client).
- Unknown: P38: in the game, a dragged distance lifts by itself as a debuff lands, really clear of the row (measured), in a fight; the same with the debuffs 6 down.
- Covers: dragspot alone, one debuff. Not: Retail, more rows of debuffs, an icon with it (offline).
- Added before it was run: P39: Distance text (each place's: "10–15 yd", "> 10 yd", "> 10"), picked in the nameplate's Fine tuning,
  changes the real plate's words at once, and its line and list look right. Offline: rangetextmatrix, 264 cells a client.

## Run 20 (q3325, Forever, 2026-12-30): 0 pass, 1 fail, 0 errors
- FAIL P38: not lifted, and in the shot the distance isn't on the plate at all. Cause not known: the step logged neither its box nor
  its place. Not it, by offline replay: going straight from one enemy to another.
- The step's own faults: at -30 one debuff at the bar's left end doesn't reach it (the bar is about 208 wide in the shot, taken as
  120), so not lifting was right; Settings can't open in a fight, so P39 wasn't judged; the Layout tab was off (handlePlateStyle).

## Reevaluation before run 21
- Now: the page first, out of a fight; the spot over the bar's left end; the Layout tab on for the test; the box, words, plate, sizes
  and scales logged as you target, as the debuff lands and, if it isn't shown, after a refresh.
- Unknown: P38, P39, and why nothing was drawn in run 20: which of box, words, place or gate says no.
- Covers: all three in one run, one debuff. Not: Retail, more rows of debuffs, an icon with it (offline).

## Run 21 (qb0f6, Forever, 2026-12-30): 8 pass, 0 errors, all six shots opened
- P38 YES: over the bar's left end, the distance went over the debuff by itself as it landed, in a fight; still over it with the
  debuffs 6 down, dragged and with Above; with them 60 down, back where it was put.
- P39 YES: "> 10" and "> 10 yd" picked in Fine tuning, the page's picture and the real plate both followed.
- Run 20's missing distance did not come back, and its cause is NOT known: this run turned the place's own switch on, had the page
  opened first and another spot. If a player reports it: the State lines of dragspot say which part says no.
- Offline only: Retail, more rows of debuffs, an icon with it.

## Reevaluation before run 22
- A player, 2026-12-30: an icon slipped under the next one (B331), the distance still on the debuffs (B332), and its ends moving as
  its words change (new: Position > Align text). Cards: Tools/audits/2026-12-31-range-first-spot, -moved-sides, -align.
- Broke: run 21 only lifted a dragged spot and Above; a distance moved off On it, Right, Left or Below never looked at the debuffs.
  No test ever looked at the icons right after a login with a row kept from before v2.1.81.
- Unknown: P40: the first icon stands apart from the second after a real login. P41: On it lifts by itself as a debuff lands, and
  Right, Below and Above moved down are clear of it, measured. P42: with real text the chosen end stays put; the line fits its page.
- Covers: P40 keptlogin + kepticons (one Reload, one target), P41 sidespots (one debuff), P42 aligntext + alignends. Not: Retail,
  Left, more rows of debuffs, an icon with it, the level box and elite mark (offline: range-moved-sides).

## Run 22 (q0c6e, Forever, 2026-12-31): 15 pass, 3 fail (the test's own), 0 errors, all nine shots opened
- P40 YES: after the Reload the icons stood 36.7 and 36.7 apart.
- P41 YES: On it lifted by itself as the debuff landed; Right, Below and Above moved down clear of the row in the shots; one beside the
  row (four debuffs by then) stayed where it was put. The places are secret on a plate in a fight: the shots are the proof.
- P42 YES, though alignends said FAIL three times: it took the bar's place off the words' without the bar's own scale. Each choice's
  own end gave the same 94.30 while the words went from 36.7 to 53.3 and 44.2 wide: a wrong end would have differed by 4 to 8. The step
  counts the scale now, not run again. The line fits its page and covers nothing.
- Offline only: Retail, Left, an icon with it, the elite mark.
