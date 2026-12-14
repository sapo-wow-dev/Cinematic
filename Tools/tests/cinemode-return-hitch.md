# CineMode coming back drops frames (B58): test ledger
Goal: find why a player on v2.1.56 gets a big stutter every 15 seconds.
Code: Effects.lua (ns.UpdatePlates: duels.needsPlates, 932d8a3c), Dev/DuelTargetTest.lua (cinereturn)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | A slow frame as CineMode comes back, with Duel Vision holding friendly players' plates and bars, and not without it? | forever | NO with 3-10 players near: middle slowest frame 34 ms with, 37 without (Emote Vision on, its cards hold the plates either way) | run 1 (q3476) |
| Q2 | The same with Emote Vision off (v2.1.55 held no friendly plates at all then)? | forever | A small one: 35 ms with (35, 35, 31), 21 without (38, 21, 21), 5-7 players. 14 ms, 1 under the test's 15 ms line, so its PASS is a close one. Not a massive drop here; a bigger crowd not measured | run 1 (q3476) |
| Q3 | Any slow frame that comes every 15 s standing still in CineMode? | forever | NO in 35 s: one frame over 33 ms (34 ms at 1.4 s, ours 0.09 ms) | run 1 (q3476) |
| Q4 | Our own code's cost, v2.1.55 against now? | both | no difference on the replay bench (it can't show the game's own plate work) | compare.py, 2026-12-14 |
| Q5 | The Shoulder Cam's Follow HUD, changed a lot in v2.1.56 (the user's idea)? | both | No sign of it. Nothing in it repeats every 15 s (read in full). Replay with the user's settings, Shoulder Cam and Follow HUD on, v2.1.55 against now: 0.362 to 0.358, 0.614 to 0.649, 0.190 to 0.165 ms a frame; a full look costs about 0.075 ms offline. Both are on in the user's saved settings, and q3476's 35 s at rest had no repeat (its log doesn't name them). Open: the new look as the game lays its stack out again (followRest.AtOnce), not run in game on retail, nor timed in a fight | compare.py, shoulderfollowmatrix, 2026-12-14 |
| Q6 | Anything else in v2.1.56 that repeats? Both releases side by side on the bench, 200 s idle (Cinema, Subtle, Shoulder Cam; both clients) | both | No spike, no setting writes, heap 1.3 MB more (about 55 MB in the bench), same growth | period run, 2026-12-14 |
| Q7 | Another addon that keeps friendly players' plates off | both | NEW in v2.1.56 with Emote Vision off: Duel Vision's hold writes them back on each time. Reset every 15 s: 13 write-backs in 200 s against 0 in v2.1.55, no end to it (Core.lua LOOP_MAX 5 in LOOP_TIME 10 s only stops a fast one). With Emote Vision on v2.1.55 did the same. Not known: whether the player has such an addon, and what each flip costs in a crowd with it | cycle run on the bench, pretend addon, 2026-12-14 |
| Q8 | Does Duel Vision let go of them now? | both | YES: at the sixth switch-off in a session, however slow, till a /reload; what Emote Vision holds is as before | Tools/offline/duelplateyieldmatrix.lua, fix card 2026-12-14-duel-plates-yield.md |

Left out: fights (plate settings can't change in one), cities and dungeons (Duel Vision doesn't watch there), the player's own setup (not known: their /cine log).

## Plan tree
- Q1 or Q2 yes: the hold is the cause here. Fix: ask for the plates only once a duel could be near, or keep them held between returns; the log's held / plates added lines say which half costs.
- Both no: the lead is out for this setup. It stays open as possibly ours; the player's /cine log and profiler report come next.
- Q3 yes: the times in "slow frames" name the period; next, what ran in those frames (the profiler's frames by owner).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-14 | /cine debug cinereturn (q3476), level 6 mage, Elwynn Forest, 3 other addons or fewer | Q1, Q2, Q3 for this setup | The player's stutter not seen: their game, addons, settings and crowd aren't known. At most 10 players near, so how Q2 grows with a crowd is open |

Offline: Tools/offline/cinereturnkit.lua forever and retail ALL PASS; a pretend 200 ms frame as the bars come on is caught (FAIL), settings back. Before queueing it showed the user's own settings (friendly players' plates on in the game's settings) would have hidden the difference: the run sets the game's default and puts theirs back.
