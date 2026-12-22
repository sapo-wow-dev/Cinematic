# Second minimap: test ledger
Goal: keep catching nodes without the faded minimap having to be the one that scans.
Code: Dev/SecondMapTest.lua (probe); UI/NodeSweep.lua; parked drawn copy Dev/MinimapCopy.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game make a second minimap (CreateFrame "Minimap") that draws terrain? | forever | NO: "Unknown frame type 'Minimap'" | run q1f2c |
| Q2 | Does it hear dots, shown and at alpha 0, and does the real one still? | forever | moot (no second map) | |
| Q3 | Do the two share zoom or icon size? | forever | moot (Q1 NO) | |
| Q4 | Real minimap at alpha 0 in place: do only the game's dots (and arrow) show? | forever | NOT only dots: the gold dot, the arrow and the quest areas stay; map and ring go. Two round buttons beside it stay too. No ore/herb dot looked at | run q1f2c shots |
| Q5 | Can the dot pictures be swapped to show only ore/herbs? | forever | NO, no Minimap:SetBlipTexture | memory quest-giver-reveal (70862); Tools/engine/api/forever.txt |

| Q9 | Does a <Minimap> written in an addon's XML file make a second one? | forever | NO: "Unable to create frame type: Minimap" at load (Dev/SecondMap.xml:4) | the user's error window, 2026-12-21 13:25 |

## Plan tree
- Q1 and Q2 yes, Q3 nothing shared: build A (the second map scans out of sight, the first stays where it is).
- Q1 yes, Q2 no: A is out; B.
- Q1 no: B (floating dots, sweep off) or the drawn copy (Dev/MinimapCopy.lua).
- Q4: says what B would look like (arrow, quest outlines left over).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q1f2c) | 2026-12-21 | /cine debug secondmap | Q1, Q4 | Q2, Q3 moot |

## Dots-only trial (the user, 2026-12-21: "Build the trial")
Code: Dev/DotsOnly.lua, `/cine debug dotsonly [on|off]`; test `/cine debug dotsonlytest`.
| # | Question | Answer | From |
|---|----------|--------|------|
| Q6 | With CineMode faded: in place, full size, dots drawn, Quest POIs off, back after? | YES: a gold dot (arrow up) and yours, no quest areas | run q97dc, shot _130946 |
| Q7 | Does Track Quest POIs off also drop the turn-in "?" dots? | open: no "?" was in range | |
| Q8 | Do ore and herb dots show, and new ones appear while walking? | dots show, move and new ones appear (3 to 6 gold dots, above/below arrows kept); their kind not named | run q587a shots _131612 to _131720 |

Runs: 2 (q97dc) 6 pass. 3: the user asked for pictures of each state, walking too.
Run 3 (q587a): 6 pass. Found: "Turn it off" left it on (putBack restored the earlier on); fixed, not rerun.

## Reevaluation before run 4
- Broke: run 1 took CreateFrame's refusal as "no second minimap". The game makes its own from XML, never tried.
- Unknown: whether an XML <Minimap> in an addon loads; draws; hears dots shown and at alpha 0; leaves the real one drawing and hearing; shares zoom or icon size.
- Covers: step xml (loads, draws, real one unharmed), hear (both maps, alpha 0), shared (zoom, icons). Not covered: cost, in combat, indoors.
\nQueued q921d removed unrun: the load error answered Q9. XML file and toc line removed.\n
## The copy with dots (the user, 2026-12-21: "Add the dots")
Code: Dev/MinimapCopy.lua (dots, continuous whole-grid scan), Dev/MinimapCopyTest.lua (`/cine debug copydots`), two dev hooks in UI/NodeSweep.lua.
| # | Question | Answer | From |
|---|----------|--------|------|
| Q10 | Do the scan's dots land where the real minimap's do? | YES: standing 4 of 4 in place; after walking 3 exact, the dot by the player once about a dot and a half off (right in the shot before; moved or misread, unknown). Not copied: the up/down arrows and dimming | run q5e54 |
| Q11 | Do they keep up while walking; how long is a pass, how often cut short? | YES: dots stay at their places over 80 yd; a pass 1.2-1.4 s; 13 whole, 2 cut by turning the camera | run q5e54 |
| Q12 | Is the pointer under the scan in the way when playing? | open | the trial |

Run qc53e: 25 to 32 passes cut short, the pointer resting on action bar buttons, which had brought the bars up (shots _133530 / _133603 show them, with tooltips): the sweep was right to stop. The player did not walk (same coordinates), and the copy did not draw in the standing picture (no saved place). All three now handled by the test / copy.

## Icons, height (the user, 2026-12-21: "icons aren't the same ... no dulling ... no arrow")
| # | Question | Answer | From |
|---|----------|--------|------|
| Q13 | Copy draws the game's own dot (Interface\Minimap\ObjectIcons, row 2 cell 1): same look? | YES: 5 of 5 dots, same art, same places (the copy's terrain a bit brighter than the real map in that shot) | run qe9f5 shots _144853 / _144857 |
| Q14 | Does the minimap's mouseover data or tooltip differ for a dot above / below (dimmed, arrow)? | NO way found: same fields (dataInstanceID, type=21, one line), text and color secret, width unreadable. The arrow hover's shot missed its tooltip | run qe9f5 |

Q14 correction (audit 2026-12-21, from the engine rules, no run): the run read the text lines' widths, which are secret. The tooltip FRAME's width is plain (rule forever.minimap.dot-tooltip-width-plain, tested on 71139): NodeSweep.lua cursor.NameDot names ores and herbs by it, and an up/down arrow adds exactly the font size. So for a dot whose name fits, kind and "has an arrow" can be read; which way it points can't, nor anything for an unknown name. Not rechecked on 71542 with this scan.

## Can it be played with (the user, 2026-12-21: "Build the test", after the audit)
`/cine debug copyplay` (mouse) and `/cine debug copypad` (gamepad UI), in Dev/MinimapCopyTest.lua.
| # | Question | Answer | From |
|---|----------|--------|------|
| Q19 | Can a pass leave the world under the pointer (cursor, mouseover) and still hear dots? Ways: mouse motion off, mouse off, motion passed through, empty hit rect | open | copycursor |
| Q20 | With no scan while the pointer is on a unit or world object: does the NPC stay, does scanning come back, and is play still annoying? | open | copyplay npc, play |
| Q16 | With the gamepad UI on, does the scan finish passes and hear dots, standing and while the sticks walk and turn? | open | copypad |
| Q17 | How much of the time is the pointer taken, and is the world under it lost during a pass (NPC mouseover)? | open | copyplay ground, npc |
| Q18 | Do quest areas show over the copy between passes, and blink during one? | YES both: between passes the area (and the turn-in ?) show over the copy as on the real map; during a pass the area is gone and the ? is a plain dot | run q40ba shots _161853 / _161901 / _161905 |
| Q12 | (again) Playing normally for a minute: passes cut and why, and does the user notice it? | open | copyplay play |

Run qdc67 (copyplay, 2026-12-21): Q17: the pointer is taken 20% of the time (16 of 60 s playing); with it on an NPC, 0.0 of 4.4 s of scanning kept the NPC (10.5 of 15.6 s between passes). Q12: the user answered "Annoying" (camera turning cut 4 of 28 passes while playing). Q18: not looked at (no quest area there).

Run q3af1 (copypad): Q16 standing with the gamepad UI: YES, 4 whole passes, 6 points, 2 dots, shot _151621 right. Walking / turning with the sticks: skipped by the user ("lets do gamepad later").

Run qa9e5 (copycursor): Q19 NO. As now: NPC kept 0.1 of 4.3 s, dots heard. Mouse motion off / mouse off / motion passed through / empty hit rect: NPC kept 4.1-4.3 of it, 0 points heard. Left: no scan while the pointer is on something (rule forever.minimap.mouseover-needs-the-mouse).

Run q8973 (copyplay npc play, the pause): Q20 YES: NPC kept 20.0 of 20.0 s with no scan, scanning came back, the user answered "Didn't notice". But it scanned less: 8 of 60 s (15.9 before), about half the minute held for the pointer (the log doesn't say on what). Quest areas still not looked at.

Q21 ANSWERED NO (run qcd7a, shot _162742, the user also saw it on their screen): with Track Quest POIs left on, scans still finish and hear dots (whole passes 1 -> 5, points 8 -> 73, 0 errors), but the quest area's edge draws a pale half circle with a line, about 190 px, on the world at the pointer (mid-screen), not on the minimap. So the blink is the price of no arc. The shot was full screen; the minimap alone hid it.
Q21 (user: "Test it", 2026-12-21): can the scan leave Track Quest POIs on so the area and ? stop blinking? Was: copyplay areaon (ns.devKeepQuestTrackingTill, UI/NodeSweep.lua). Known from run q5565: left on, an area's edge drew an arc at the pointer while the map moved under it; rule forever.minimap.settracking-in-fights says with it off no arc. Expect the arc to show; the run says whether it shows on the copy, and whether passes still finish and hear dots.

Run q40ba (copyplay areas, standing inside the tracked quest's area, zoom 1): Q18 above. The pass turns Track Quest POIs off (cursor.QuestTracking, UI/NodeSweep.lua: a quest area answers the pointer and drew an arc at it), so the area and the ? blink once per pass. Only the inside-the-area look (pale hatched rim) was seen, not an area's edge from outside.

## Plan: quest areas that don't blink and don't arc (the user, 2026-12-21: "create a plan for all probes for this")
Goal: the area (and the ? marks) stay on the copy through every scan, with no arc on the world.
Known first (no run): the area is drawn by Minimap itself and ignores alpha (rule forever.minimap.blob-outline-hide); a blank mask + all 12 Set{Quest,Task,Arch}Blob* setters at 0 + RingScalar 0 together hide it, and the sweep still hears ore (tested 2026-11-10, at rest, not while the map moves); tracking off removes the arc (run q5565, q5803). The game's own world map draws an area with a `QuestPOIFrame` (Blizzard_SharedMapDataProviders/QuestBlobDataProvider.xml:5, loads on Forever): SetMapID, SetFillTexture/SetBorderTexture, SetFillAlpha/SetBorderAlpha, SetBorderScalar, DrawBlob(questID, true), DrawNone; the frame is the whole map's size and the blob is drawn in map-normal places. Nothing of ours has made one.
Idea (way A): hide the real area for good (the tested mask + setters), keep Track Quest POIs on, draw our own area on the copy with a QuestPOIFrame of the zone's size, placed by the player's map position like the tiles are.
Fallback (way B): leave the blink (today). Way C: tracking off only while a pass runs, as now.
Probes, ONE run, in this order (each writes its answer before the next; none needs the one after):
- P1 Can CreateFrame("QuestPOIFrame") be made on Forever (no template; the XML one is virtual), and do its methods exist? Log the error text if not. If NO: way A is dead, stop at P3.
- P2 Does DrawBlob(superTrackedQuestID, true) with SetMapID(C_Map.GetBestMapForUnit("player")) draw anything on a frame sized to C_Map.GetMapWorldSize px? Shot with it on a solid backing, whole map, then zoomed to the player.
- P3 With the real area hidden (mask + setters + RingScalar) AND tracking left ON, standing in the area, is there an arc on the world during a scan? (the key question: it is what Q21 turned up). Shots a second apart, whole screen, three in a pass.
- P4 Same state: do the ? marks, the area's mouseover lines and the dots still behave? (dots heard per pass vs tracking off; the quest title/objective lines don't count as dots, NodeSweep.lua:763; any change in passes ending early.)
- P5 Place: our area against the real one (real map unhidden for this shot only, CineMode off, as Compare does), standing inside, then walking to the edge: same outline within a few pixels, same moves as I walk. Needs the zone size and the player's position in map units; log both. If off, log the numbers for a scale fit; do not guess.
- P6 Look: our fill / border alpha and textures against the real one's in the same shot (the world map's are UI-QuestBlob-Inside/Outside, 128 / 192 alpha; the minimap's are not read). Log the real ones' alphas by the Get calls if they exist.
- P7 Super track changes: click another quest, then none, then a quest in another zone (outside the zone map): does the area follow (SUPER_TRACKING_CHANGED), and does a quest with no area leave nothing.
- P8 Mouse and layer: our frame has the mouse off (EnableMouse false) and sits under the faded real minimap's dots; the pointer sweep hears the same as before. Shot the copy with dots.
- P9 Cost: ms per frame of the frame moving each frame and DrawBlob redrawing (when the zone map is big), `ns.ProfileAdd` around it and the profiler's recording; compare with copy-only. Also memory.
- P10 States, as the skill asks: outdoors only (indoors the copy is off); in a fight (a protected map: SetTracking works in fights, rule settracking-in-fights; our own frame is not protected); a dungeon / instance has no position (copy off, say so); gamepad UI on (copypad still); a second quest area at once (only the super tracked one draws on the real map: our way draws the same one); minimap rotation on (log CVar rotateMinimap first; the copy has not been checked with it).
Plan tree: P1 NO -> way B, record the rule, done. P1 YES + P2 NO (draws nothing) -> log what it did, way B. P2 YES + P3 arc still shows -> hiding does not stop the arc, way B (or way C stays). P3 no arc + P5 outline within a few px -> build way A as a Dev setting of the copy, then the confirm run. P5 off -> log the numbers, fit the scale in the same session offline, one more run.
What I'd still need after a YES, so it goes in this run: P9 cost and P10 states (the build can't be judged without them).
Step in the test: copyplay step "areamine" (new, after areaon). Hooks needed first: the hide in the real minimap's own code is `ns.SetMinimapBlobsHidden(true)`, already there; the copy builds the frame in Dev/MinimapCopy.lua.
Not queued: waiting for the user's OK.

Run q0a4e (copyplay areamine, 2026-12-21): P1 YES (QuestPOIFrame made, methods all there, mouse off). P2 YES after a redraw: the first draw showed nothing (shot _164214 same as the game's alone), after off/on ours drew (_164224). P3 NO: with the game's area hidden (as far as the log says) and tracking on, the arc still drew on the world in shot 4a (_164232); our frame is clipped to the copy, so that arc is the game's. P4: plain dots still heard (passes 3 -> 8, points 4 -> 82, 0 cut). P5: the diagonal edge lines up with the game's to a few pixels, from the middle; the user did not walk (the position is the same in both asks), so the edge from outside is not seen. P6: ours is blue-filled with a hatched ring (world map look), the game's is a pale rim only; ours' square corners show outside the round copy. P7: another quest with no area: nothing on either, correct; draws 1 -> 11 during 72 s (the key follows the pixel size; not looked into). P8: mouse off. P9: 0.040 ms a frame, worst 1.15 ms; memory +28 MB over the run, NOT a clean measure (no collect before and after). P10: rotate 0, outdoors; fights and the gamepad UI not run. Plan tree: P3 NO. Way A (hide the game's, tracking on) is dead for the arc. Left: way D = tracking off during a pass as now plus our own area always drawn (it does not depend on tracking), restyled like the minimap's rim and clipped round; the game's own area then blinks under ours (same place within pixels).

## Reevaluation before run 15 (areamine, queued as q0a4e)
- Broke: the plan that the scan could leave Track Quest POIs on (run qcd7a: the area's edge drew an arc on the world); a one-shot of the minimap alone had hidden it until the full-screen shot showed it.
- Unknown: whether we can make a QuestPOIFrame on Forever and draw the area ourselves (P1, P2); whether the tested hide (blank mask + blob setters) stops the arc with tracking on while the map is moved (P3); whether dots, ? marks and mouseover still behave (P4); the outline's place against the game's, inside and at the edge (P5, P6); changing the tracked quest (P7); mouse and layer (P8); cost in ms and memory (P9); rotation, instances, fights, the gamepad UI (P10).
- Covers: copyplay areamine answers P1-P9 in one run (7 shots); P10 only rotation / instance / indoors are logged, fights and the gamepad UI are NOT in this run (a fight run is a second test; copypad exists for the gamepad). Not covered at all: our area in the round corners (a frame can't take the round mask, so the square's corners may show it; seen in the shots).

## Q22-Q24: a ping for every dot (the user, 2026-12-21: "it only pings one ... it has to fade out before it can scan again ... Build and queue")
Checked in the code first: the real cursor sweep stops at the first node (`Probe(STEP, {}, IsNode...)`, UI/NodeSweep.lua:3329) and holds one spot (`cursor.spot`, up to `cursor.FOR` 120 s) with no new sweep while it holds (`cursor.Reveal`). I had said it pinged every node: wrong, corrected to the user.
| # | Question | Answer | From |
|---|----------|--------|------|
| Q22 | With the copy scanning all the time, does each new dot get its own ping, and is none pinged again while it stays? | YES: 2 nodes each pinged once, not again over two more passes, in all three rounds | run q0cd2 |
| Q23 | Is the game's own ping ring seen over the copy (the real minimap stays faded in place)? If not, does our pulse show instead? | YES the game's ring shows over the copy, but only ONE ring at a time: 2 PingLocation calls in a pass, one ring (on the dot, none on the ? ), still there 2 s later. Ours shows both (shots _165757, _165813) and is gone by 3 s | run q0cd2 shots _165741 .. _165815 |
| Q24 | A NEW dot walked into while the first ones are remembered: pinged once, the old ones left alone? | YES: 2 nodes before, 3 after, 3 pinged, 3 remembered (no repeats). The shot after the walk (_165859) was too late for a pulse | run q0cd2 |
Also seen: the quest turn-in ? counted as a node and was pinged (no filter in the copy's scan: the real feature drops known spots, cursor.Known). The user's point stands: the real Nearby Dots pings one and holds; the copy's scan hears all and pings each once.
Not in this run: kinds (ore, herb, treasure, unknown: the copy's scan has no names yet, every dot pings), fights, the gamepad UI. Our pulse is a gold disc, not the game's art (not found in the export: the ring is the engine's).

## Plan: filters and kinds for the copy's pings (the user, 2026-12-21: "plan for adding filters and other aspects we need")
Gaps from run q0cd2: a quest ? was pinged as a node; no kinds; the game draws ONE ring, so several nodes need our pulse.
- F1 Classify each heard point like the real sweep does. The sweep already judges every dot in Hear (known spots, quest,
  area, target, names, Judge). A dev hook `ns.devSweepClass(dx, dy, text, result)` hands the copy that verdict; a
  point is a NODE only when its text is the plain dot (cursor.DOT). Known spot, quest, area, target and a dot the
  user's filters skip are not pinged (the same filters the real feature uses: Questie, group, corpse, map pin).
- F2 Kinds: for a node, `ns.DotKinds(name, result)` then `ns.DotPingWanted(kinds)`, so the copy follows the player's
  own Nearby Dots "ping the dot" ticks (minimapDotPing, default ore,herb). A node not wanted is remembered, not pinged.
- F3 Several nodes at once: our pulse on every fresh wanted node, coloured by kind (ore blue, herb green, treasure gold,
  unknown white). The game's ring only for the NEAREST fresh node (it can draw one; the last call won before).
- F4 Counts for the verdicts: per pass, nodes / quests / known / skipped / area / not wanted, and what each dot was.
- Q25 Does the copy's pass drop the quest ? and known spots (no ping on them) and still ping real nodes? Q26 Do kinds
  follow minimapDotPing (a kind unticked: no ping, still remembered)? Q27 With 2+ wanted nodes, does the game's ring sit
  on the nearest and our pulses on all?
- ANSWERED run 17 (q5530, 11 PASS, 0 errors, 9 shots opened): Q25 YES: the quest ? was dropped ("a quest of yours") and the
  ore pinged; the target's mark was dropped too (E). Shot _172221/_172242: pulse on the ore only, none on the ?, no game ring on it.
  Q26 YES for tick off (E, all unticked: 0 pinged, 0 ring calls); with ore,herb ticked the ore (kind ore, read by name width) pinged.
  Q27 NOT SHOWN: only one wanted node stood in D (you were moving, 7 yd/s, dots changed 2 -> 1), so one ring + one pulse; the
  unfiltered rounds (B, C) showed pulses on both dot and ? and A one game ring on the ?. Open: 2 wanted nodes together; kind colours
  are too pale to tell in the shot. Round A's ring went on the nearest (the ?), as built.
- Test: `copyplay ping` rounds gain "D filtered, kinds from the player's setting": log each dot's class, the setting, and
  verdicts for Q25-Q27; one shot with 2+ pulses. Runs as run 17 (reevaluation due before run 19).

## Reevaluation before run 19
- Broke: the plan was probes only; run 18 settled the pings (Q22-Q27), so what is left is not a probe but a way to try the copy by hand: the user asked for a dev-only box on the Minimap page (Nearby Dots) to turn the copy scan on and off live.
- Unknown: whether the box builds on the real Minimap page and ticks live (on, a whole pass, off); whether the tile art picks itself on the first tick outside the test; whether the page lays out clear around it. Not covered: combat, the gamepad, drawn-map places, square minimaps, addon pins, memory, and a quest area that does not blink.
- Covers: copyplay row answers the box (verdicts and one shot of the page). The rest stays open and is for the user's own comparing in play; a post-mortem follows when the work is done.

## Reevaluation before run 16
- Broke: the assumption that the real Nearby Dots already pings every node (it stops at the first, holds one spot and scans no more till it fades; found by the user, then in the code), and that hiding the game's quest area would stop the pointer's arc (run q0a4e: it still draws).
- Unknown: whether the copy's all-the-time scan can ping each new dot once and none again (Q22); whether the game's ping ring shows over the faded real minimap under the copy, or only our pulse does (Q23); whether a dot walked into later is pinged while the old ones are left alone (Q24); also still unknown and NOT in this run: kinds for pings (the copy's scan has no names), fights, the gamepad UI walking, the quest area's look and corners, memory cost.
- Covers: copyplay ping answers Q22-Q24 in rounds A (game's ring only), B (our pulse only), C (both, then a walk to a new dot), with whole-screen shots of each; it cannot answer kinds or fights, which need other steps.

## Reevaluation before run 13
- Broke: the quest-area step was skipped in qdc67 (nothing said how to get an area on the minimap: only the super tracked quest's is drawn, rule forever.minimap.supertrack-rim-arrow).
- Unknown: quest areas over the copy between passes and during one; then combat, walking with the gamepad, drawn-map places (inns), addon pins, cost in ms.
- Covers: copyplay areas (quest areas, between and during, against the real minimap). The rest only if the user goes on with the copy.

## Reevaluation before run 10
- Broke: the runs so far proved the look (dots, arrows) with the mouse held still; the audit found nothing had tried playing with it, nor the gamepad.
- Unknown: gamepad hearing; how much of the pointer the scan takes and what that loses; quest areas over the copy and during a pass; what cuts passes in normal play; whether it bothers the user. Not covered by these runs: cost in ms, combat, drawn-map places (inns), addon pins, square maps.
- Covers: copypad still/move (Q16); copyplay ground/npc (Q17), areas (Q18), play (Q12).

## Reevaluation before run 7
- Broke: that a kit wait's check may sleep (it is called under a pcall, so run 6 ended with no hover data); the offline stand-in did not call the check, so it did not show it.
- Unknown: whether the game's gold dot on the copy looks like the real one; what the mouseover data and tooltip say for a plain dot and for an arrow (above / below) dot; whether playing with the scan on gets in the way (Q12, the user's own trial, not a run).
- Covers: plain and arrow steps answer the data question, stand answers the look (shots side by side). Q12 is left to play. If the hover data shows no difference, the arrow and dimming cannot be copied from it.
| Q15 | Faded real minimap left in place over the copy between passes: do its dots and arrows show over the copy, in the right places? | YES: between passes 5 of 5 with arrows and dimming, as the real map; during a pass ours, all bright | run qb9e2 shots _145338 / _145347 / _145350 |

## Vanishing quest area and dots (the user, 2026-12-22: "sometimes the blobs/ore dots disappear for a few seconds")
Code: Dev/MinimapCopy.lua timeline recorder (`ns.MinimapCopyTimeline`, `ns.MinimapCopyCompare`), `copyplay vanish | blobflip | record | areaalways`.
| # | Question | Answer | From |
|---|----------|--------|------|
| Q28 | Does a pass's list lose dots that are still in view (a pass that heard less)? | NO: 13 whole passes, 0 lost in view, the list held | run qc94d |
| Q29 | Who re-applies the whole tracking list (25 SetTracking calls) after our flip of entry 24? | the game: stacks end in Blizzard_Minimap/Minimap.lua:899 (SetSelected). Ours only index 24 (NodeSweep.lua:2117 start, :2039 end). The stack of the burst after each flip was not taken (only the first call of a burst), so that it follows OUR flip is read from timing | run qaf43 |
| Q30 | Do passes cut at once by a window under the pointer still flip tracking? | YES, 12 of 25 passes in qc94d, every 4 s. Now not started with a window under the pointer (OnWindow, Dev/MinimapCopy.lua): 1 of 7 cut in qaf43 | runs qc94d, qaf43 |
| Q31 | What does the quest area do around a pass, frame by frame? | GONE for the pass (1.3 s), then fades back soft over about 1.5 s: out about 2.8 s of every 5.3 s, 6 of 6 cycles. The dot stays (ours, without its up-arrow during the pass) | run q92a5, the user's recording 2026-12-22 06-20-00.mp4 (ffmpeg, 20 fps) |
| Q32 | Does the dot vanish for seconds? | NOT in the recording (one dot). The user saw it at other times: open | |
Decision (the user: option "scan less when still" is a hack): keep the scan rate; our own area on the copy stays on under the game's (way D without hiding the game's: hiding it writes the world map's blob alphas, B75).

## Reevaluation before run 4 (areaalways)
- Broke: the guess that the list drops dots (Q28), and that a pass leaves no mark in a hands-off picture a second (the recording shows the area gone and fading back).
- Unknown: which art makes our area match the game's minimap rim (five looks); whether ours under the game's gives a double rim in the 1.5 s the game's fades in; the corners (square box outside the round copy); the first draw (redraw after 0.3 s); cost with it always on; dots lost at other times (Q32: needs a recording while walking near several dots).
- Covers: areaalways answers the look, the double rim and the cost in one run (15 shots). Not covered: corners at the edge of a large area, fights, rotation, the gamepad, several dots.

### Run qb97b (lookvideo, recording 07-48-59)
- Ours now draws (4 watched quests, no super tracked one): an area was on screen in every frame of 32 s, no gap.
- Looks: 1-2 blue (game's is lavender), 4 black blob (wrong art), 3 and 5 lavender like the game's. Default is now 3.
- Still open: square corners (not seen at this size), dot dropouts (Q32, needs a recording walking by several dots), arrow on our dot during a pass.

### Run q120a (record, recording 08-20-50, level 6 warrior, Elwynn)
- 6 whole passes, 0 cut, 0 dots lost in view; every pass heard 3 node dots, 0 text-only, 0 nothing; the real minimap has no pin child frames (4: Frame, Button, Button, MinimapBackdrop).
- Recording: in every pass the quest area is gone and the dots' small arrows are gone; our 3 dots show (same places as the real ones within a few px); the blue squares are map art and stay. Ours drew no area (not logged why; q8571 logs it).

### Run q8571 (record, 08-33-53)
- Ours had 10 quest ids (10 watched, 9 on the map 1429), draws=1, no error; the recording (passes at 0-2, 9-11, 22-26 s) still shows NO area in any pass. So the list is not the cause. Next: q99cb (areaeach, one id alone per pass).
- Why the pass moves the map and flips tracking (NodeSweep.lua header, rule forever.minimap.questpoiframe-and-arc): the game answers only for the real mouse (build 70862); the area edge ignores alpha and drew an arc at the pointer; only tracking off stopped it. No tested way around either.

### Run q99cb (areaeach, druid Riverglades, recording 08-47-11)
- 4 ids alone, one per pass: 96015 "A Miner Problem" draws its area in the game's place and stays up through its pass; 94890, 92743, 94679 draw nothing (no area near). So ours works for a quest that has an area.
- Next: q1b25, the warrior in Elwynn, every quest in the log (the game's outline there belonged to none of the 10 watched / on-map ids in q8571).

### Run q1b25 (areaeach, warrior Elwynn, recording 08-50-11)
- The quest log held the same 10 ids as watched/on-map (nothing new). One at a time, in the world-map look: 60 "Kobold Candles" (about 5 s), 47 "Gold Dust Exchange" and 91775 "Book Return" (about 12 s together) drew a blue-filled area at the game's outline place and it stayed through their passes; the other 7 drew nothing. Timing read from the recording is good to about 1 s.
- q8571 drew all 10 at once in look 3 (ring) and showed nothing: look 3, or several at once? Next: lookvideo on the warrior (all 10, five looks, one per pass).

### Run q73a7 (lookvideo, warrior Elwynn, all 10 watched quests at once, recording 08-55-06)
- ALL 10 at once draw: look 1 (filled blue) and look 2 (blue glow outline, no fill) show in the pass, in the game's place; look 3 (ring) draws nothing visible; look 4 a black blob; look 5 thin outline only. So several at once is fine and q8571 failed because of look 3. CORRECTION of the qb97b note: the lavender outline then was the game's own fading in, not ours. Default is now look 2 (the game's own is the same white-blue glow, hollow).
- The user's point, dots: the real minimap (later in the cycle) shows about 5 yellow dots, some touching; during a pass ours shows 2-3. Merge reach is 18 minimap units (MERGE, Gather): two nodes closer than that become one. The timeline now logs "merged dots (points, widest gap)" per whole pass; `record` dumps it (lookvideo does not).

### Run qfcbc (record, warrior Elwynn): no recording, 9 s, 1 whole pass (9 points -> 4 dots); the merge-spread probe cannot tell one dot from two (a dot is heard over a disc up to 2 x hearRadius = 30 across, so 23 is normal). Replaced by a split: heard points more than 2 radii apart cannot be one dot (Split in Dev/MinimapCopy.lua, ns.NodeHearRadius from NodeSweep.lua), no extra reads. NodeSweep's Locate (fine grid, one point a frame, hundreds of probes) was judged too slow for a 1.3 s pass.

### Run q4c0a (record, warrior): again 9-10 s, no recording. 2 whole passes, 11 points -> 5 dots (the run before: 9 -> 4); widest gap 23 in two clusters, under 2 hearing radii (30): the split did not trigger. Real dot count not read. Next q926b (dotcount: shots of the real minimap after each pass, ours counted in the log).

### Runs q926b / qb30c (dotcount, warrior Elwynn)
- 3 real dots, 3 drawn in all passes. The user confirmed (screenshot 09:46) the pair is there: two close dots at the NE of the outline plus one S. Compared with the run shot: S dot and first NE dot in place; second NE dot about 8 px further out than the real one. Timeline was not printed by the step, so whether the split fired is unknown. qfd81 prints it.

### Close nodes, step 3 (built 2026-12-22, not yet run)
Plan: show nodes that sit close or on top of each other. Sim (Tools/sim/minimap-pair-sim.py, grid step 16 as shipped, radius 12-15): a pair 12 apart is told from a lone dot 94-100% of the time with four passes whose grid is shifted half a step, 9 apart 53-95%, a lone dot never. Built: the cursor sweep's grid shifts per pass (ns.devSweepShift), every point tried is recorded (ns.devSweepProbed), the last four passes' points are clustered and a cluster no single dot explains becomes the fewest discs that cover it and clear the quiet points (Resolve/Centers in Dev/MinimapCopy.lua). Run: dotcount at the close pair; the fit lines in the log show the points and the dots found, the shots show the real minimap. Question: does ours draw the same count as the real minimap, and where do the pieces sit.

### Run qe68a (dotcount, druid, Booty Bay / Stranglethorn: NOT at a close pair)
One cluster of 10 heard points over four passes (a lone dot, 16 units across): the fit said 1 dot every time, so no false split. Fit cost 1.3-3.2 ms a whole pass. Ours drew 1, 3, 2, 3 dots in the four passes: the far dots (220-227 yd) came and went. Cause found in the code: the reach test used the unshifted grid, so a positive shift reached 11 units further on one side and 11 less on the other, and edge dots flickered with the shift. Fixed (Probe's phaseX/phaseY: the lattice moves, the disc it fills doesn't). The close pair itself is still untested: the screenshots show Booty Bay's yellow NPC dots, not ores.
