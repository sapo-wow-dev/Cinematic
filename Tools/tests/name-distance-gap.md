# Enemy names by distance: test ledger
Goal: hostile names stay up all the way in, with no gap about 30 yards off.
Code: Plates/PlateParts.lua (farWatch, ns.PlateSightFloor)
Report (2026-12-21): a player's names drop out for a few steps about 30 yd off; a friend's (hunter) show only within about 30 yd. Forever assumed (not said).
Test: /cine debug namegap (Dev/NameGapTest.lua)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Past 28 yards, does a dimmed name-only plate keep its name? | forever | code: yes (floor nil) | PlateSightFloor |
| Q2 | Within 28 yards, is a plate in plain view still dimmed (alpha < 0.99), so its name hides? | forever | open | run 1 |
| Q3 | Is a name hidden for any other reason on the walk in? | forever | open | run 1 |
| Q4 | At what distance do hostile plates and their names start; head names past it? | forever | open | run 1 (log and shots) |

## Plan tree
Q2 yes -> the cause: the near check trusts a dim that distance causes. The log's alpha by sight tells the dim's values: hide only at the occluded level (nameplateOccludedAlphaMult), or not for distance dim. Q2 no, Q3 yes -> the log's words name the hold. Neither -> not reproduced here yet; ask for /cine log (both players).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q466f) | 2026-12-21 | namegap | Q4 in part: past the plates the game's own head names show (tiny red text in the shots, UnitNameHostleNPC 1); occluded or far plates read 0.40 to 0.16 past 28 yd | Q2, Q3: the test turned enemy plates on, so every plate had a full bar (body share nil) and the hide rule never ran: the test's fault. Its PASS means nothing. The character also held nameplateMinAlpha 1 (no distance dim), and hostile names off before the run. |

## The friend's log (2026-12-21, v2.1.69, hunter, frFR)
Held for them: UnitNameNPC=1 (their own All NPC names, which CineMode writes off: Friendly NPCs' names row not ticked). UnitNameHostleNPC not held, and the game's All NPC names choice writes it 0 (Blizzard Nameplates.lua). Hostile and Neutral rows ticked Always. Inferred: past plate range nothing names a hostile. Q5: with that setup, does CineMode leave no setting that names far enemies? (run 2, step allnpcs).
| 3 (qf262; q1b59, qebf5 replaced unrun) | 2026-12-21 | namegap | Q5 YES, the bug: All NPC names + Friendly NPCs unticked: CineMode on reads UnitNameNPC 0 and UnitNameHostleNPC 0, no far enemy names in the shot. Q2 YES, the bug: names alone hidden within 28 yd while the plate was dimmed by distance (alpha 0.58 to 0.99, nameplateMinAlpha at its default 0.6), back at full alpha; shots show nearer mobs unnamed while farther ones are named. Q3: no other hold seen | The hidden times are floors: the test samples only between shots. A friend's plate range is not known. |

## Fix (2026-12-21, user OK'd both)
Effects.lua: "Names: enemies, for All NPCs" set. PlateParts farWatch: hidden only at or under the wall dim (nameplateOccludedAlphaMult). Offline: Tools/offline/farenemynames.lua (3 of 13 fail on the old code, all pass now). Run 4 confirms both in game.

## Reevaluation before run 4
(The one before q58fa counted it as run 4; q58fa was the queue's run 3.)
- Broke: "a dim over 0.41 is never a wall, under it always is". The reporter's gap came with min alpha 1, and a min alpha under 0.4 or a wall fade of 1 breaks the built threshold.
- Unknown: Q6 what each odd fade setting does to plates in view and behind walls (min, max, wall mult, others' fade with a target); Q7 whether the planned threshold, min(min alpha, max alpha) - 0.01, gets them right; Q8 whether every NPC Names choice keeps enemy names in CineMode; Q9 yellow mobs far off.
- Covers: odd = Q6, Q7 in view, with and without a target; wall = Q6, Q7 behind a wall; choices = Q8, Q9 (shots). Not the reporter's own values (asked for).

## Result
q58fa (2026-12-21, namegap, 2 PASS 0 FAIL, errors 0): CineMode on reads UnitNameNPC 0, UnitNameHostleNPC 1 and far enemies are named; on the walk (nameplateMinAlpha at 0.6) no name hidden within 28 yards. Both fixes proven on Forever. Retail: offline only.

## From the players (2026-12-21, after q58fa)
- Friend: range 41. `/console UnitNameHostleNPC 1` worked, game setting All NPCs: the first bug is confirmed on their setup.
- Reporter: the gap had been "working well" (they say Balanced kinda worked); `/console nameplateMinAlpha 1` brought it back. Not explained: our reproduced gap needs a distance fade, which 1 removes, and Cinematic never writes this setting. So the reporter's gap may be another cause: open. Asked for their /cine log.

## Run qa865 (2026-12-21, odd / wall / choices): mostly unusable, the test's fault
- This character has Hostile NPCs' names row not on Always (the q58fa walk rode on allnpcs setting it): every mob but the target had no name by setting. odd's FAIL is false, wall's PASS means nothing.
- odd: clicked Ready while running: the six untargeted variants saw no mob near.
- Learned (Q6 in part): nameplateNotSelectedAlpha works (0.5: others 0.50, target 1.00; default -1). Walls read 0.40, 0.28 at max alpha 0.7, 1.00 with the wall fade 1. A far plate in view read 0.24.
- Q8 YES: CineMode leaves UnitNameHostleNPC 1 under Hostile and Quest, Interactive and All NPCs; 0 under Quest and None, as your choice. Q9 not tested (no yellow mob).
- Fixed in the test: both steps set the names rows, and wait until you stand still with a fitting plate within 28 yards.

## Run qc2c0 (2026-12-21, odd / wall): answered
- Q6: the built rule (hide under the wall fade's value) hid a mob in view at wall fade 1 (0.60) and at min alpha 0.3 (0.30). Walls read 0.40 (min 1 and 0.3 too), 0.28 at max 0.7, 0.15 far. Others faded 0.5 (with a target) replaces the alpha: walls read 0.50 too.
- Q7: min(min alpha, max alpha) alone would have hidden every other name at others faded 0.5. Built: under the lowest of min, max, not-selected, selected (skipping -1) less 0.05. Replayed offline from these readings (farenemynames): all pass.
- Cost: where a fade reaches under the wall's (min 0.3, others 0.5 with a target, wall fade 1) names show through walls.
- Next run confirms in game (odd, wall).

## Run q63c3 (2026-12-21, odd / wall): confirmed
- 2 PASS, errors 0, 15 shots checked. Every mob in view named under all odd settings; walls hidden (0.40 at min 1, 0.24 at defaults, 0.12 at min 0.3).
- As expected: with the wall fade off or others faded 0.5, the Raider behind the wall is named.
- One 0.53 at max alpha 0.7 was hidden 0.1 s after dropping (stepping out of sight).
- Q6, Q7 closed. No yellow mob tested (Q9 stays offline only).
