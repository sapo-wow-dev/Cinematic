# Minimap target mark: test ledger
Goal: say why your soft target shows on the minimap (user report 2026-12-03, Forever, a gold-and-red mark on the Skeletal Warder)
Code: Dev/MinimapTargetTest.lua, Tools/offline/minimaptarget.lua (nothing in Cinematic sets it: the only SetTracking is NodeSweep's herb/ore switch)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game have a minimap "Target" tracking filter? | forever | YES, Enum.MinimapTrackingFilter.Target = 16384 | api docs; Blizzard_Minimap/Camelot/MinimapConstants.lua (loads on camelot) |
| Q2 | Can the player untick it in the tracking menu? | forever | NO in the normal menu: CONDITIONAL_FILTERS, not OPTIONAL_FILTERS, so CanDisplayTrackingInfo leaves it out, and Uncheck all sets it back on (Mainline/Minimap.lua:743). Only listed with CVar minimapTrackingShowAll | game code (export older than Wow.exe: re-check) |
| Q3 | Is it on for the user? | forever | YES, index 21 of 24, active; GetDefaultTrackingValue says false anyway; minimapTrackingShowAll=0 | run 1 (qf0e1) step 1 |
| Q4 | Does the mark follow a soft target with no hard target? | forever | YES: gold-and-red mark on a soft-only Venom Web Spider, no target | run 1 shot WoWScrnShot_120326_102028 |
| Q5 | Is the mark the Target filter (gone with it off)? | forever | YES: same soft Starving Dire Wolf held through both shots (no change logged), no mark with the filter off, mark with it on | run 3 (q4589) shots 103800 / 103803 |
| Q7 | Does a SetTracking call or a screenshot drop the soft target? (runs 1 and 2 lost it within 3 s of both) | forever | NO: it drops on its own (hold A, nothing done, lost it); B and C lost it the same way | run 3 (q4589) |
| Q6 | Can an addon turn it off (C_Minimap.SetTracking on its index)? | forever | YES out of combat: ok, active reads false, then true again | run 1 step 2 |
| Q8 | Does the mark bring Cinematic's faded minimap up (the user, 2026-12-05)? | forever | YES before the fix: the cursor sweep heard it as a secret dot no node name fits (unknown, reveals), minimap to 0.54 | run 11 (qad0d), target rule OFF |
| Q9 | Does the target kind (UI/NodeSweep.lua NodeKind, cursor.TargetDot) stop it? | forever | YES: its width matches your target's name, heard as "your target's mark (not a node)" in both sweeps, minimap stayed at 0.00 | run 11 (qad0d), rule ON |
| Q10 | When can the mark reveal at all? | forever | Only while Find Herbs, Minerals or Treasure is on: Forever's only working sweep is the cursor one (canSweep=false, the game won't answer the pretend mouse), and it waits without gathering tracking | run 9 (q307c) |

## Plan tree
Q4+Q5 yes -> the game's Target filter marks soft targets; answer the user, and if they want it gone, offer an opt-in Cinematic box (Q6 yes) or the minimapTrackingShowAll menu way. Q5 no (mark stays with filter off) -> another source: Focus filter or an addon; the read step's list and the units lines show which. Q4 no -> the user had a hard target in the screenshot.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-03 | /cine debug minimaptarget (qf0e1) | Q3 Q4 Q6 | Q5: the OFF shot lost the soft target (test's fault: it never checked the soft target held through the shot). Fixed: on/off/on, each held or retaken |
| 2 | 2026-12-03 | /cine debug minimaptarget (q8891) | nothing new | Q5: the soft target (Skeletal Raider) was lost 3 s after SetTracking(21, true, no change) + the ON shot, and never came back as the SAME guid; you reported facing an enemy with its nameplate up (ISSUE), skipped. Test's fault twice: it wanted the same enemy, and it never timed what drops the soft target. Fixed: every softenemy change logged; A nothing / B same-value SetTracking / C shot alone timed apart; any soft enemy counts |
| 3 | 2026-12-03 | /cine debug minimaptarget (q4589) | Q5 Q7: all answered | none. Test fixed after: shot C counted "held" though the soft target flickered off and back during it (before/after guid only); a shot now needs no softenemy change during it. Step 2 marked proven |
| 4-10 | 2026-12-05 | /cine debug minimaptarget reveal (q95c4 qaa6b q4c0a q0c04 qfbc0 q307c q60b4 q8376) | Q10 | Each a test fault, one per run (should have been modelled offline first, rule replay-recordings-before-rerun): kit's CineMode off; soft target only; no sweep in 6 s; names read once; a quest reveal credited to the target; wait reasons not logged; no gathering tracking (now the queue's character check); Nearby Dots holding the minimap past the ON wait (now ns.CursorSweepLetGo) |
| 11 | 2026-12-05 | /cine debug minimaptarget reveal (qad0d) | Q8 Q9: all answered | none. Step 3 marked proven |
