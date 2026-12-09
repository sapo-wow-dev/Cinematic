# After-fight recovery events: test ledger
Goal: after a fight the player frame and the Calm Timer's early end wait only for the health and power you see, not for power the game hides (a cat druid's mana, combo points)
Code: Frames.lua (vitals watcher ~8641, PowerCounts ~6721, IsPlayerRecovering ~8725), Core.lua (calm, ~5175)
Case: support 2026-12-07, Forever, v2.1.45, Daylight UI 2.7, druid in Cat Form: UI up ~60 s after each fight, "calm: healthy 58.2 sec after the fight ... power secret (ENERGY)", portrait fading before the bars.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Health and power secret out of fights? | forever | YES (player log: "health secret, power secret (ENERGY)" after the fight) | player log 2026-12-07 |
| Q2 | Does a cat druid get UNIT_POWER_UPDATE for MANA (or COMBO_POINTS) while in Cat Form, out of a fight? | forever | YES, MANA every 2 s (23 in 45 s); no COMBO_POINTS out of a fight | run 1 (qfd23), rule forever.unitpower.update-kind-readable |
| Q3 | Is UNIT_POWER_UPDATE's power kind readable (not secret)? | forever | YES, readable (0 secret of 37) | run 1 (qfd23) |
| Q4 | How long do those events keep "recovering" true, against the shown power only? | forever | as now 42 s, filtered 15 s after one shift (game's own check: 42 s, matches "as now") | run 1 (qfd23) |
| Q5 | How much of the player's 55-58 s is their health coming back (by design) vs hidden power? | forever | open: needs a fight; Q4 says whether hidden power alone can reach that | after run 1 |
| Q6 | With no frame fading (every Show in row off) and Exit Calm Timer when healthy on, does a fight longer than the Calm Timer end it at once at full health ("calm timer ended 0.x sec after the fight")? | both | Forever YES: a 26.6 s fight, Calm Timer 4 s, cut 0.10 s after its end (health read as full and the frames pass made to rest by the test); retail open | run q8589 (/cine debug calmend) |

## Plan tree
Q2 yes, Q3 readable, Q4 "as now" much longer than "filtered" -> fix: PowerCounts(kind) skips a power event whose kind isn't UnitPowerType's (secret kind: counts, as now); confirm run = this test with the fix (game's check = "filtered").
Q2 no -> hidden power isn't it; the 55-58 s is health regen (by design: Calm Timer 60, ends early at full + 6 s): the reply says so and points to calmTime / calmFullAfter.
Q3 secret -> can't filter by kind; way B: count only events where UnitPower of the shown type is the one that... (secret too) -> no filter possible; say so.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| fix | 2026-12-07 | Frames.lua PowerCounts(kind) | offline Tools/offline/powerkind.lua: 6 PASS (fails the MANA case on the old code) | - |
| 2 | 2026-12-07 | vitalsrecover (qd66f), confirm | the game's check quiet at 14 s = filtered 14 s (the old way 30 s; 13 MANA events skipped); 3 PASS, 0 errors | Q5 (health's share after a real fight): by design, not tested; 2 runs used |
| 1 | 2026-12-07 | vitalsrecover (qfd23) | Q2, Q3, Q4: hidden mana counts, 42 s vs 15 s; branch "filter by kind" | Q5 (health's share after a fight): no fight in this run, by plan; the fix makes it moot for mana |
