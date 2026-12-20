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
| 2 | 2026-12-20 | q1c40 | GetXPExhaustion() reads on Forever (11698); no debuff with rested XP. Stopped at setup as meant | Q1, Q2, Q4: needs a character with no rested XP |
| 3 | 2026-12-20 | qa4a7 (campdebuff) | Level 1, no rested XP: Camp Benefits at 60 s, with the debuff Boosted Rest (1229451, 3600 s); rested XP then 20 | Q4 half: whether a sit with Boosted Rest on (and rested XP there) gives it again. Q1: end times were not logged after arrival |

## Run 4 (q0e34, campbar, 2026-12-20): 6 pass, 1 skip, no errors
- No rested XP at the start. At 60 s: Boosted Rest and rested XP 20, NO Camp Benefits.
  The bar filled to 98%, waited, went at 90 s (one fade in).
- Second sit, Boosted Rest on: nothing in 75 s; the bar came and filled again (one fade in).
- Q4: rested XP isn't what stops Camp Benefits here (none at the start, still none came).
  Why it came in run 3 and not here: unknown.
- Once a sit: not proven in game (no grant or renewal to ignore); camptimer.lua pins it.
- Open: a sit that gives only Boosted Rest, or nothing, still shows the Camp Benefits bar.

## Run 5 (q304e, campbar, 2026-12-20): 6 pass, 2 skipped by the user
- Q1 YES: seated, Camp Benefits renews every 60 s (+60.1, +60.0 s, same instance). This is
  the bug's cause, seen in game.
- Once a sit PROVEN in game: came at 60 s, then 2 renewals: the bar once, one signal.
- With Boosted Rest on, a sit shows no bar (+487.9 s; the addon's log 11:06:03).
- Not seen: the bar filling on Boosted Rest ALONE (Camp Benefits came the same moment).
  It can't be forced; camptimer.lua pins it.
- "card doesnt show" / "seems broken": step 4 waited on the fire's card, which comes once a
  minute (shown 11:02:19, the next hovers were inside it). Steps 4-5 cut; 100 s now.

## Changed after run 4 (2026-12-20, the user's OK)
- The bar fills and goes as Boosted Rest arrives, as with Camp Benefits; with Boosted Rest
  already on, a sit starts no bar (SleepingBag.lua). camptimer.lua cases 6-8 (3 failed
  before). Not yet seen in game.

## Reevaluation before run 4
- Broke: "the buff only comes with no rested XP" was taken as fact and made campbar stop
  early; run 3 (campdebuff) then could not tell a renewal (no end times after arrival),
  never put the bar on screen, and 90 s held one grant at most.
- Unknown: Q1 does the game renew it while you sit, how often; Q4 does a sit with
  Boosted Rest and rested XP give it again; does the fixed bar come once a sit; does the
  next sit bring it back.
- Covers: one campbar run (campdebuff folded in and removed). Steps 2-3 (200 s seated:
  ends, rested XP, Boosted Rest, bar, signals) answer Q1, Q4 and once a sit; steps 4-5
  the next sit. If the buff never renews, once a sit stays unproven in game (SKIP) and
  rests on camptimer.lua.
- Offline: passed with the buff on or not, no renewals, a stand mid-watch, already sitting,
  and fails on a bar that comes twice.

## Fixed 2026-12-20 (8b2d5fa1)
- Once a sit: the bar closes after its 5 s full and ignores renewals (SleepingBag.lua);
  CAMP_BENEFITS not signaled again till up or moving (Campfire.lua). The fading line no longer
  redraws as "Well-Rested 0/3". Pinned by Tools/offline/camptimer.lua cases 3-5 (failed before).
- The queued run now confirms it in game, and still answers Q1 and Q4.

## Found by run 1
- The user's report, not yet probed: Camp Benefits is only given with no rested XP. If so, the timer
  fills, waits at 98% and goes at 90 s for anyone with rested XP, a buff that never comes.
- Q4 (open): is that true, and does GetXPExhaustion() say it?
