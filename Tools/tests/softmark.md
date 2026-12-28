# Soft target indicator: test ledger
Goal: know whether Cinematic can put a better indicator on the unit you soft target (Enable Action Targeting = softTargetEnemy 3), on its plate and later unit frames (the user, 2026-12-17)
Code: Dev/SoftMarkTest.lua (/cine debug softmark, gamepad UI off). Builds on: Plates/PlateParts.lua mark rows (target, focus, mouseover, aggro), Blizzard_NamePlates.lua:187 (the game's soft icon)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What is the checkbox? | forever | softTargetEnemy 3 (Any) on, 1 (Gamepad) off; Blizzard_SettingsDefinitions_Frame/Combat.lua:182 | game source |
| Q2 | Does the game draw its own icon on the soft enemy's plate? | forever | YES, but small and dark: 24 px at size 19, texture Cursor Crosshair_UnableAttack_64, over a plate far above the enemy (shot 112125). Not a good indicator as it is. Its texture follows the cursor state (UnableAttack here); whether it is a red sword in range is not known | run 2 (q6f5e) step 3 |
| Q3 | Soft target plate: found by token (GetNamePlateForUnit("softenemy")) and by UnitIsUnit scan, do they agree? | forever | YES: 24 of 24 picks, 0 differ (run 1 had no enemy plates: CineMode off by the kit) | run 2 step 2 |
| Q4 | PLAYER_SOFT_ENEMY_CHANGED: fires for every change? what can the handler read at once? | forever | YES: 35 events in 50 s, 0 changes without one; the handler reads the new value. Rule forever.softtarget.enemy-event-and-flicker | run 1 steps 2, 4 |
| Q5 | The flicker: how long are the gaps, same unit back? | forever | HEAVY: soft target absent in 79% of looks turning among enemies (38% in a calmer 20 s); 12 of 17 gaps came back to the same unit, 0.1-2.6 s; other-unit gaps 2.5-4.7 s. Hold time to pick: run 2 logs shown% and changes for 0 / 0.3 / 0.6 / 1 / 1.5 / 2.5 s | run 1 |
| Q6 | Can a frame of ours be anchored to the soft plate's bar, and follow it? | forever | YES: the gold box sat on the bar in the shot (112128), moved with each pick, 0 blocked, also in a fight. The test's check called it wrong because GetPoint() on it errors "Can't measure restricted regions" (fixed: the test remembers the anchor). Rule forever.softtarget.plate-and-box | run 2 step 4 |
| Q7 | With a hard target held, is the soft target another unit? | forever | NO in 113 of 113 looks (12 s): it was the hard target. Rule forever.softtarget.same-as-hard-target. One short window | run 1 step 5 |
| Q8 | In a fight: event, plate by token, reads of softenemy, anchoring: secret or blocked? | forever | MOSTLY: with a hard target held the soft target did not exist in 112 of 113 looks (why: NOT KNOWN, one window); when it did, UnitGUID / UnitIsUnit read plain, the plate was found, anchoring was not blocked. Rule forever.softtarget.in-fight | run 2 step 6 |
| Q9 | Can a unit frame be built for it (health, name, class readable)? | forever | PARTLY: out of a fight name, level, class, canAttack, reaction read plain; health and healthMax are secret even out of a fight (a StatusBar can show them). In a fight not read (it did not exist at that moment) | run 2 step 1, 2 |
| Q10 | Retail | retail | not probed: the user brings it up | |
| Q11 | Does the built row (gold chevron, 1.5 s linger) sit on the soft target's plate, never on two or a wrong one, and let go about 1.5 s after a loss? | forever | YES: 27 changes, 0 wrong plates, never on two, let go after 1.51 s (one loss timed) | q1aca, 2026-12-28 |
| Q12 | Do the home page's eight lines and the Soft target page fit in real letters? | forever | YES: 39 views, 0 wrong, shots looked at | q5f40, 2026-12-28 |

## Plan tree
Q2 shown + readable -> the cheapest better indicator is the game's own icon: a setting that holds SoftTargetIconEnemy 1 (and Size) while CineMode needs it, styled by the existing Soft target icon part.
Q2 too small/unclear + Q3/Q4/Q6 yes -> a Soft target row in the mark grid (same styles as focus/mouseover), driven by the event, one UnitIsUnit pair per change. Needs Q5 to pick a hold time against the flicker.
Q8 secret/blocked in a fight -> out of a fight only, or by token only (no UnitIsUnit).
Q9 readable -> a soft target frame later; else plate only.
Run 2 picked: Q2 icon too small -> our own box row; Q6 yes, Q3 yes, Q4 yes -> build the Soft target row on the event, anchored by SetPoint, no GetPoint. Hold: from the table, 1.0 s shows 87% / 70% of looks with 19 / 8 changes, 1.5 s 97% / 78% with 16 / 8, 2.5 s 100% / 96% with 6; the choice is the user's (a mark that lingers on a unit that is no longer soft target vs a blink).
Q7 same unit mostly -> the row stays quiet when the soft target is your hard target.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-17 | testqueue q3ef3: /cine debug softmark | Q4, Q5, Q7 | Q2, Q3, Q6, Q8, Q9: the test's setup (CineMode off by the kit = no enemy plates; the fight step's target not logged). Also a test bug: the icon step returned early and left SoftTargetIconEnemy at 1 on the account (found in config-cache.wtf; the put back ran in a fight and gave up) |
| 2 | 2026-12-17 | testqueue q6f5e: /cine debug softmark (why setup) | Q2, Q3, Q6, Q8 mostly, Q9 partly, hold table; 16 pass 3 fail, 0 errors, 0 blocked | the 3 FAILs: 2 were the test's GetPoint check (fixed), 1 is the same in the fight. Left open: why the soft target is absent in a fight with a hard target; the icon in range; the unit frame reads in a fight. Not worth a third run before a build is decided. NOTE: the account's SoftTargetIconEnemy was still 1 at the start of this run (left by run 1); run 2's icon step put it back to "1" (its start value), so it stays 1 until reset by hand |
| 3 | 2026-12-17 | testqueue qc8a7: /cine debug softmark read (why test-bug) | the reset WORKS: SoftTargetIconEnemy was 1, set to 0 at the start, verdict PASS; 4 pass 0 fail, 0 errors, 0 blocked; config-cache.wtf no longer holds the line | nothing new asked. Changed: the read step sets the leaked SoftTargetIconEnemy (left at 1 by run 1, kept as "start value" by run 2) back to the game default and fails if it is not there; the account showed it stuck at 1 in a screenshot (sword icon over a boar) |

## Built, 2026-12-28
The user, 2026-12-28: "Gold chevron, 1.5 s linger, off by default, with its tests".
- Row kind `softtarget` (Core.lua), a line under Target on Nameplates > Style (PlatePageMore.lua) and a Kind in the rules grid (Options.lua). Not in markOrder: put in right under Target as it's turned on, so no migration.
- Watch: ns.softMark (PlateParts.lua). Events only while the row is on; one timer; two plates drawn again a change.
- Never on your hard target (Q7: it's the same unit). No linger on a dead enemy, or when the next soft target has no plate.
- Offline: softtargetmark.lua (both clients), platepage.lua smart / views, softmarkkit.lua (this test rehearsed).
- Not covered in game: a fight with the built row (Q8's facts only), retail.
- In game, 2026-12-28, forever: q1aca 11 pass, q5f40 6 pass, no errors. Every shot opened.
