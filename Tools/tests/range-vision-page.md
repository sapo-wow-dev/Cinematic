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

## Plan tree
- P1 or P2 a wrong picture: the art's atlas or its cut fixed, the lab's stand-in with it; only that step again.
- P3 icon or Distance missing at the target frame: its frame made while a fight held it (BoxOf): a step out of a fight.
- P5 blank reads: an item's data not in yet; the longest gap is logged. 45 yd never seen: the stop goes on that client.
- P6 disagrees: the row and the distance ask at different moments; the reads either side are allowed 5%.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | q1a6a Forever (22 pass, 0 errors) | P5, P6; P1-P4 in part | Vignette: edges equally bright with it on and off (cause open). Claws: 0.75 s long and gone before the paced shot, and no check of its own. Place pictures: the shot waits 1.5 s, the bear walks in. Retail (22 pass, 0 errors, log rangeHintTestLog): P5, P6 yes (200 of 202 reads, over 45 yd to 5-8, 6 blanks); vignette missing there too, Beacon empty (its ring art isn't on retail) |
| 2 | 2026-12-25 | q8596 Forever (31 pass, 0 errors), every shot opened | P1, P2, P3, P4 YES: vignette and its breath drawn, Claws mid swipe, Cone, gold brackets' tile, gap over the name, place pictures out of range, arrivals | nothing: retail 31 pass, 0 errors, vignette, Claws, Cone and Beacon's arrow drawn (P7 YES) |

After run 2: on retail the marks sat a bar too high, on the next plate: the name is inside the bar there. No lift now (Visions/RangeLooks.lua, YouArt.NameLift); checked offline on both, not seen in game.
