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
