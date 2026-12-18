# Minimap flash at a reload (FlareUI): test ledger
Goal: after a /reload with FlareUI the minimap shows as a blank black box in its bronze frame, then goes (player report 2026-12-17). The map at rest reads alpha 0 in CineMode; the box is a flash.
Code: Support/FlareUI.lua (hooked follow of MinimapCluster + Minimap), Frames.lua (the fade, FadeOutHeld batching), Dev/MinimapReloadFlashTest.lua (/cine debug minimapflash)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What sets the minimap's alpha at login and later? | forever | login: FlareUI Visibility.lua:341 (fade group, from UnitFrames:8005) sets the cluster to 1 at 0.2 s; again at ~3.4 s (RaidFrames:1746) and 3.8 s (BossFrames:673) | runs 2 qb87a, 3 q5b34 |
| Q2 | Why was ours late after FlareUI's write at ~3.5 s? | forever | the minimap's alpha was only checked by the frames pass: 3.4 s late | run 2 |
| Q3 | Is an alpha write by FlareUI undone at once with the hook? | forever | YES: 3.39 s and 3.84 s writes back to 0 in the same instant; putback step 3 pass | run 3 q5b34 |
| Q4 | Why does our first fade land 2.2-2.3 s after the map is up at login? | forever | NOT a delay: the first frame is drawn (map at alpha 1), the second frame is 1.89 s long, our tick (accumulated under TICK) first ran in it. Fixed: tick clock starts at TICK at login; map drawn 0.000 s after the screen drops | runs 8 qbc49, 9 q44c0 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-17 | qcb6c minimapflash | timeline: up 0.16 s, ours 2.16 s, 2nd flash 3.4-4.8 s | callers showed only [C] |
| 2 | 2026-12-17 | qb87a minimapflash | callers named (Q1, Q2) | why ours waits at login (Q4) |
| 3 | 2026-12-17 | q5b34 minimapflash | the hook works (Q3) | Q4 |

## Reevaluation before run 4
- Broke: the plan was one flash with one cause; there are two. The 3.5 s one was FlareUI writing alpha and our put-back waiting for the pass (fixed, run 3). The login one (up 0.16 s, ours 2.3 s) is not FlareUI's write alone: our own first fade is what is late, and no run saw why.
## Reevaluation before run 7
- Broke: run 5 (qf123) showed ShouldBeCinematic not asked for 2 s after the world was entered; I took that for a sleeping tick (nothing woke it at PEW) and added ns.WakeTick("login"). Run 6 (q7be1) failed that: first fade still 1.93 s after PEW. So the tick was not asleep, or something else gates it. The guess had no log behind it (never assume).
- Unknown: is the tick asleep or awake during the 2 s (idleTick.sleep.on)? Does it get past its early returns (idleTick.runs)? Which gate (Pace wait, startSnap window, the second half) holds ShouldBeCinematic? Is the same hold there without FlareUI? Is the WakeTick change needed at all (remove it if not)?
- Covers: run 7 (dump) polls idleTick.runs, sleep.on, dueAt and look time every 0.1 s: tells asleep vs awake-but-returning. It does not tell which early return holds it if awake (that would be one more probe), nor the without-FlareUI case.

## Earlier reevaluation (kept)
- Unknown: why our first fade lands ~2.2 s after the map is up at login (entry made late? CineMode not on yet? the pass or the fade-out batch holding it?); whether the same wait happens without FlareUI; whether other frames (not just the minimap) are held the same 2 s.
- Covers: run 4 (step dump) polls the Minimap entry every 0.1 s for 4 s: managed count, entry present, enabled, CineMode, alpha/applied/target. That answers Q4's three candidates for the minimap. It does not answer the without-FlareUI question (a later run with FlareUI off) or other frames (the poll names only the minimap).
