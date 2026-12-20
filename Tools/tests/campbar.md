# Camp Benefits bar flashing: test ledger
Goal: the bar fills while you sit by a fire and shows once, not in and out (B105).
Code: QoL/Campfire.lua, Visions/SleepingBag.lua, Visions/Cards.lua; test Dev/CampBarTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Seated by a Welcoming Campfire, does Camp Benefits' end move later again and again? How often? | forever | open | run 1 step 3 |
| Q2 | How many times does the bar fade in while seated, and what is true at each (wanted, put away for a card, resting, cards up)? | forever | open | run 1 step 3 |
| Q3 | Offline: a renewal every 10 s reopens the bar each time | - | yes | camptimer probe 2026-12-20 |

## Plan tree
- Renewals move the end and the bar reopens with each: fire CAMP_BENEFITS once per sit (Campfire.lua).
- Fades with "put away true" or a card up: the card row is the cause; fix the line's place in the row.
- Fades with "resting false" or "since" restarting: the resting read flickers; fix the timer's restart.
- One fade only in 200 s: not reproduced; ask the reporter for /cine log and their version.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-20 | qceb9 | No buff came: one fade in at 9 s, gone at 100 s (the 90 s give-up), no flashing, no errors | Q1, Q2 with the buff: the user says it only comes with no rested XP; the test did not check that (now it stops at setup) |

## Fixed 2026-12-20 (uncommitted)
- Once a sit: the bar closes after its 5 s full and ignores renewals (SleepingBag.lua);
  CAMP_BENEFITS not signaled again till up or moving (Campfire.lua). The fading line no longer
  redraws as "Well-Rested 0/3". Pinned by Tools/offline/camptimer.lua cases 3-5 (failed before).
- The queued run now confirms it in game, and still answers Q1 and Q4.

## Found by run 1
- The user's report, not yet probed: Camp Benefits is only given with no rested XP. If so, the timer
  fills, waits at 98% and goes at 90 s for anyone with rested XP, a buff that never comes.
- Q4 (open): is that true, and does GetXPExhaustion() say it?
