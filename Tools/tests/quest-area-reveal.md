# Minimap Quest areas reveal (Forever, quest-log path): test ledger
Goal: Quest areas brings the minimap up only while the game really draws a quest's area on it, never for the gold rim arrow alone.
Code: UI/NodeSweep.lua (QuestsOnMinimap, QUEST_AREA_REACH, ns.QuestRevealReport), UI/Why.lua (TriggerNow); test Dev/QuestAreaTest.lua; offline Tools/offline/questareasupertrack.lua, questlookidle.lua

Seen 2026-12-05 (the user, Stranglethorn, /cine debug tracking): view radius 233 yd; Tiger Mastery (area, 91 yd, reveals), Panther Mastery (area, 180 yd, reveals); the minimap drew no quest area, only a gold arrow on its rim (screenshot). So the 25 yd reach was not the cause there: both spots sit well inside the view.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the minimap draw an area only for watched (tracked) quests? | forever | NO, only the super tracked one's (Q7) | run 1 skipped it: no unfinished quest's spot in view where the user stood |
| Q2 | Are our yards right? (corners way vs GetWorldPosFromMapPos vs the game's GetDistanceSqToQuest) | forever | YES: all three agree to the yard, 8 quests | run 1 step 1 |
| Q3 | Does the GetQuestsOnMap spot's distance tell whether the area is on the minimap? | forever | NO: Panther Mastery's area drawn around you with its spot 332 yd off (view 233). A done quest's spot is its turn-in "?" and does tell (Tiger Mastery 139/159 yd, drawn) | runs 1-2 step 1 + shots |
| Q4 | Which quest is the gold rim arrow for? | forever | the SUPER TRACKED quest (Special Forces 574, 729 yd at 2 o'clock; arrow at 2 o'clock). Not a quest area's rim arrow | run 1 step 1 + shot; rule forever.minimap.supertrack-rim-arrow |
| Q5 | Does C_Minimap.IsInsideQuestBlob / GetQuestPOIBlobCount answer on Forever, for a usable "area drawn" test? | forever | both answer (no error); IsInsideQuestBlob false everywhere (outside every area); blob counts 0-44, 0 for done quests and for Kurzen's Mystery. Whether a count > 0 means "drawn": not needed. IsInsideQuestBlob true in the middle of a drawn area (q5d28), false on its edge (qe2ff) | runs 1, 4, 5 |
| Q7 | Does the minimap draw an area only for the super tracked quest? | forever | YES: super tracking moved to Kurzen's Mystery: Panther's area gone, arrow at 8 o'clock (Kurzen's way); none: no area, no arrow. Q1 follows: watching alone draws nothing | run 3 step 3 shots |
| Q6 | Gamepad UI matters? | forever | no: the minimap draws areas the same with either input (no gate) | reasoning |
| Q8 | B75 (a player, 2026-12-16): does flipping the questPOI CVar (character, "the quest POI system will be used") take a drawn area away, with CineMode on and you inside the super tracked quest's area? | forever | YES: questPOI 0: IsInsideQuestBlob true -> false, the blue ring gone in the shot; back to 1: true, ring back. Our hide flags false throughout (map up 1.00) | run 6 (q2ad2) step 6 + shots |
| Q9 | B75: does turning the minimap Tracking menu's Quest POIs entry off (Enum.MinimapTrackingFilter.QuestPOIs, 65536; on in the player's menu) take a drawn area away? Is there such an entry on this character? | forever | YES, and the entry exists ("Track Quest POIs", index 24, on by default here): off: IsInsideQuestBlob true -> false, the ring gone in the shot; on again: true, ring back. Our hide flags false throughout | run 6 (q2ad2) step 6 + shots |

## Plan tree
- Q1 yes (areas only for watched quests): QuestsOnMinimap counts only watched quests (C_QuestLog.GetQuestWatchType ~= nil). Then need: does the watch list change fire an event we already hear (QUEST_WATCH_LIST_CHANGED) - known from apidocs, no run.
- Q1 no, Q2 off (our yards wrong): fix the yards (use GetDistanceSqToQuest if it matches the shots).
- Q1 no, Q3 the spot isn't the area: use IsInsideQuestBlob / blob count if Q5 answers; else drop REACH and require the spot well inside the view.
- Q4 yes: the arrow is the super tracker's, not a quest area's rim arrow: Why line should say which quest; nothing else.
All probed in run 1.

## Plan tree (after run 2)
- Q7 yes: Quest areas counts only the super tracked quest, and only while you're inside its area (C_Minimap.IsInsideQuestBlob) or... its edge on the minimap can't be read from the spot (Q3 no). Then need: does IsInsideQuestBlob turn true inside a drawn area (run 2 stood next to Panther's outline, outside it: false)? Run 3 logs it each look.
- Q7 no (other areas drawn too): find what picks them (watched? the blob count?), from run 3's shots.

## Built (after run 3)
Quest areas counts an unfinished quest only when it's super tracked, and then while its spot is in the view (+25 yd) or C_Minimap.IsInsideQuestBlob says you're inside it. Turn-ins unchanged. SUPER_TRACKING_CHANGED brings a fresh look. The Why page's Minimap line names what keeps it up. Offline: questareasupertrack.lua 9/9, questlookidle.lua 32/32 (its stand-in now super tracks its quest; one finished quest for the two-near check).
Open for run 4: IsInsideQuestBlob true inside a drawn area (step 4, one walk); the fix where the user stands (step 5).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-05 | /cine debug questarea (q7525) | Q2, Q4; Q5 partly. In this spot the minimap was up for Tiger Mastery's turn-in "?" (done, 139 yd, inside the view, drawn): correct | Q1, Q3: no unfinished quest's spot was in view (Tiger Mastery had been finished since the first screenshot). Steps 2-3 skipped also by the test's fault: they took only unfinished quests but step 1 never said so; fixed (the skip now says "stand nearer one"). Needs a spot with an unfinished quest within ~230 yd |
| 2 | 2026-12-05 | /cine debug questarea (q6808) | Q3 NO. Panther Mastery (super tracked by then, 190) drawn around the player, spot 332 yd; gold arrow gone | Q1, Q7: the user stood in the same spot, no unfinished quest's spot in view; steps 2-3 needed one (test's fault: a spot in view isn't what matters). Step 3 now moves the super tracking anywhere |
| 3 | 2026-12-05 | /cine debug questarea 3 (q183a) | Q7 YES, Q1 NO | IsInsideQuestBlob true inside a drawn area: never stood inside one (false every look) |
| 4 | 2026-12-05 | /cine debug questarea 4 5 (qe2ff) | The fix in game: Tiger Mastery (186, the next one, super tracked, 42 yd) keeps the minimap up, named in the Why line; nothing super tracked: its area "not drawn", nothing counts. 3 pass | IsInsideQuestBlob: false, but the shot shows the player ON the outline's edge (button clicked there): no answer. Test's fault: the button let it go on at the edge. Now asks for the middle; the button only for "nothing happened" |
| 5 | 2026-12-05 | /cine debug questarea 4 5 (q5d28) | All: IsInsideQuestBlob true in the outline's middle; Quest areas keeps the minimap up for the super tracked Tiger Mastery, named; none super tracked, none counts. 4 pass, 0 errors | - (left: one full run before the commit) |
| 6 | 2026-12-05 | /cine debug questarea full (qfd20) | Steps 1-3, 5 pass; RemoveQuestWatch on the super tracked quest cleared its super tracking | Step 4 skipped: step 2's watch flip had cleared the player's super tracking and never put it back (test's fault; the player's super tracking lost). Step 2 now keeps it first and puts it back, with a verdict |
| 7 | 2026-12-05 | /cine debug questarea full (q65d6) | Every step: 8 pass, 0 fail, 0 errors; super tracking put back after the watch flip; inside true in the middle; the fix named | - . Runs: 7 (3 of them the test's fault: q7525, q6808 steps skipped, qfd20 super tracking lost) |

## Reevaluation before run 4
- Broke: runs 1-3 (minimapareas, the support session for B75) tested our hide of the areas and icons with the minimap faded and up, with Leatrix Plus, EnhanceQoL and OpenMap on, and found nothing: the hide is off with the map up (qf1f4). The plan assumed our hide caused the player's missing areas. His paste with the map up (alpha 1.00, no other addons) says our flags are off, our shipped code never writes questPOI, tracking, watch or super tracking, and a stray saved 0 needs another addon's Lua call. So the cause is not in what runs 1-3 could see; runs 1 and 2 were also wasted on setup.
- Unknown: Q8 (does the questPOI CVar take a drawn area away), Q9 (does the Tracking menu's Quest POIs entry, and is there one on this character); whether any quest is super tracked on his side (Q7: Forever draws an area only for the super tracked one, yet he says areas for quests he does not follow were drawn); why his map is faded with areas in view (7 times in his first log); whether French matters (weak, unmatched dots still reveal as other).
- Covers: this run (questarea 4 6) answers Q8 and Q9 only, in one run: step 4 puts you inside the super tracked quest's drawn area, step 6 flips each switch and reads IsInsideQuestBlob, the blob count and a shot, then puts it back. His super tracking, the faded map and French are not testable here (his state): they wait for his paste of /run print(GetCVar("questPOI"), C_SuperTrack.GetSuperTrackedQuestID()) and the next release's /cine debug minimap.

## Run 6 (B75 support session's run 4)
| 6 | 2026-12-16 | /cine debug questarea 4 6 (q2ad2) | Q8 YES, Q9 YES (and the Track Quest POIs entry exists on Forever): either game switch off makes the minimap drop the super tracked quest's drawn area (IsInsideQuestBlob true -> false, ring gone in the shots) with Cinematic on, CineMode on, map up, our hide flags false; both put back, the ring returns | Step 4's "Quest areas keeps the minimap up, named" FAILED (reveal up false, by nil): the step ran with CineMode off (log: CineMode false), earlier runs had it on; not chased. Whether the player has either switch off: his paste says tracking is on; questPOI and the super tracked quest still unknown |

## Correction to Q7 (2026-12-16)
Q7 ("the minimap draws an area only for the super tracked quest") is contradicted: the user's screenshot shows two quest outlines drawn at once, and run 6 (q2ad2) log at 19:09:45 has both Voodoo Dues (609, watched, not super tracked) and Zanzil's Secret (621, super tracked) "inside area true" in the same look. What decides which areas are drawn is NOT known (watched? in view? super tracked plus others?). Q1 ("watching alone draws nothing") and the Quest areas reveal rule built on Q7 (only the super tracked quest counts, NodeSweep.lua QuestsOnMinimap) need a new look: they may leave out drawn areas. Not changed, not tested yet.

## Questions added 2026-12-16 (B75, after the Q7 correction)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q10 | With NOTHING super tracked, does the game draw the areas of the quests you stand in (IsInsideQuestBlob, a shot)? | forever | open | /cine debug questarea 7 (P1, P4) |
| Q11 | With nothing super tracked, the minimap off in CineMode and the Reveal boxes ticked: does Quest areas bring it up? (Code says no: QuestsOnMinimap drawn = done or super tracked) | forever | YES (q55da: reveal up false by nil, Zanzil's Secret "not drawn" with nothing super tracked) | step 7 (P2) |
| Q12 | While it is faded that way, are the areas hidden by us (flags, a shot)? | forever | YES (q55da: icons, areas hidden by us true, all 12 blob alphas 0, shot empty) | step 7 (P3) |
| Q13 | With the minimap forced up and nothing super tracked: areas drawn, our flags false? (the player's screenshot state) | forever | open | step 7 (P4) |
| Q14 | Does taking a nearby quest's watch off take its area away (watched vs not)? | forever | open | step 7 (P6) |
| Q15 | Control: that quest super tracked, the minimap off: the reveal keeps it up? | forever | YES (q55da: map up, reveal up true by Zanzil's Secret, ring drawn in the shot) | step 7 (P5) |

## Run 9 (B75 support session's run 9): /cine debug questarea 9 (q174c, 2026-12-16, after /reload)
Shots opened (10, cropped). 3 pass. A is a real baseline (map up at start, areas hidden by us false, never faded): NO ring, nothing super tracked, game says inside Zanzil's Secret. Q17 answer: the missing ring does NOT need our fade. B to F, H (SetMapForQuestPOIs again), I (watch off/on): no ring. G super tracked: ring; cleared: gone. So in this game build, on this character, right after a reload, with nothing super tracked the ring is not drawn even though IsInsideQuestBlob is true.
- Conflict: run qe11a (Cinematic not fading, nothing super tracked) drew two rings. Not known why; differences: the game had a super tracked quest (621) moments before in that run's start and was not reloaded, so the rings may be stale from it (a guess).
- Still not known: whether the player sees the same with Cinematic off (the reply asks). Shipped code never writes super tracking (grep: only Dev/ tests).

## Run 8 (B75 support session's run 8): /cine debug questarea 9 (q44b5, 2026-12-16)
Shots opened (all 8, cropped). 3 pass, 0 fail. A was NOT a baseline (map faded at the start, shot empty). B raised after fade, C 10 s later, D blob values hidden and put back by hand, E zoom nudge, F Show in Minimap off (entry removed): in all, game says inside Zanzil's Secret, our flags false, NO ring. G super tracked: ring drawn (with the quest marker); G cleared: ring gone again, marker stays.
- Not known: whether the loss comes from our fade/restore or is plain game behavior with nothing super tracked this session. Run qe11a (never faded) drew two rings with nothing super tracked, which points at our fade, unproven because A here was not a baseline.
- Next (run 9, q174c): A made a real baseline (map raised before CineMode on, run after /reload); H SetMapForQuestPOIs again; I watch off/on.

## Run 7b (B75 support session's run 7): /cine debug questarea 7 (q55da, 2026-12-16)
Setup fixed: showInMinimap true set by the test, so the minimap is managed and really fades (P2 on screen 0.00). 4 pass, 0 fail, errors +0. Shots opened (all four, minimap corner cropped and zoomed).
- Q11 YES: nothing super tracked, Zanzil's Secret inside area true, the reveal never brought the map up (up false by nil; tracking line "Zanzil's Secret (area, 29 yd, not drawn)").
- Q12 YES: faded, our flags all hidden, shot 1 empty.
- Q15 YES: Zanzil's Secret super tracked, map came up (reveal by Zanzil's Secret), blue ring drawn (shot 4).
- NEW, matches the player: P4 and P6 (shots 2, 3) have the map UP (alwaysShowMinimap, on screen 1.00, our "areas hidden by us" false) with nothing super tracked, the game says inside Zanzil's Secret, and NO ring is drawn. In run qe11a (Cinematic not handling the minimap, never faded) the same state drew both rings. Super tracking the quest (P5) drew the ring again.
- Not known: why. Lead only: the map was faded (off screen / blobs set to 0) just before P4, then our restore put the saved alphas back, and the game may not redraw unselected areas until something (super tracking) asks again. Not proven: needs a run with the map never faded this session vs faded then raised, same quest, nothing super tracked.

## Run 7 (B75 support session's run 5): /cine debug questarea 4 7 (qe11a, 2026-12-16)
Answers (shots opened): Q10 YES: with nothing super tracked the game draws BOTH areas you stand in (Voodoo Dues 609 and Zanzil's Secret 621: IsInsideQuestBlob true for both, two overlapping rings in the shots), so Q7 is wrong. Q13 YES: minimap up, nothing super tracked: both rings drawn, our hide flags false. Q14 YES: Voodoo Dues' watch taken off (watched manual -> no): IsInsideQuestBlob true -> false, its ring gone in the shot (one fainter ring left); so watched quests' areas are drawn (Q1 "watching alone draws nothing" is wrong too); watch put back.
NOT answered: Q11, Q12, Q15. With the minimap rows off and alwaysShowMinimap off in CineMode, the minimap NEVER went away in 20 s (on screen 1.00 at P2 and at P5), with the reveal saying nothing (MinimapRevealWhy up false by nil; tracking line "last look never; last reveal never") and our hide flags false. Something other than the Quest areas reveal holds it up here, not known (the player said the same, "the map doesn't fade away now"). So whether our reveal fires without a super tracked quest, and whether our hide takes the areas away while faded, were not seen. Step 4's "keeps the minimap up, named" failed again for the same reason (no look ran: the sweep runs only while the minimap is faded).
Next: find what holds the minimap up in this state, then repeat P2/P3/P5 with it gone.

## Question added 2026-12-16 (after run 7)
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q16 | What holds the minimap up when CineMode, the minimap rows off and always-show off should fade it (it never went away in 20 s in q2ad2 and qe11a, the reveal saying nothing)? A Reveal box (which one), or something else (Inspect's reasons)? | forever | open | /cine debug questarea 8 (A, B, C) |

## Run 8 (B75 support session's run 6): /cine debug questarea 8 (q0142, 2026-12-16)
Q16 partly: A (Reveal boxes as they are) and B (every Reveal box off, incl. quest givers), the minimap rows and always-show off, CineMode on: the minimap did NOT go away in 15 s or 20 s (on screen 1.00, mouse off it, not moving, kept full size false, reveal up false by nil). So it is not a Reveal box. Inspect was not asked: the test found NO managed entry for the Minimap (ns.managed has no entry with frame == Minimap, the same lookup /cine debug minimap uses, which then prints "not faded by Cinematic now"), so nothing in Cinematic was fading it. Not known why no entry is made here (the row decision, the page switch, or the entry let go): needs /cine debug minimap or /cine why on the minimap in this state. Step 8 should log why when there is no entry (the row's decision), not just stop. No verdicts in the step (a blind spot: add one).

## Reevaluation before run 7
- Broke: runs 4-6 (q2ad2, qe11a, q0142) assumed Cinematic was fading the minimap in the test. It was not: the user's profile "My setup" has Show in: Minimap OFF (CinematicDev.lua showInMinimap=false), so no entry was made (/cine debug minimap: "not faded by Cinematic now: ... minimap page handled false"), and the map never faded. So Q11, Q12 and Q15 were never asked, and the holder hunt (Q16) was a test-setup miss, not a finding about players. The test now sets showInMinimap itself.
- Unknown: Q11 (does our reveal fire with nothing super tracked and areas in view), Q12 (are the areas hidden by us while faded), Q15 (control with one super tracked), and why the player (Show in Minimap on, nothing super tracked, areas missing) sees none with the map up.
- Covers: run 7 = step 7 alone (questarea 7), standing inside one or two quests' outlines: P2/P3 answer Q11/Q12, P5 Q15, now that the minimap is managed. The player's map-up state stays unexplained by it: that needs his answer with Cinematic disabled.
