# Your target stays up (B170): test ledger
Goal: with Nameplates > Target > Nameplates on Always, the target's nameplate stays, in and out of fights, beside EllesmereUI.
Code: Effects.lua (AlwaysShownTarget), Plates/FollowGame.lua (HoldsTarget), Support/EllesmereUI.lua (plates, unit frames), Frames.lua (row:target). Test: Dev/TargetStaysTest.lua, offline Tools/offline/targetstayskit.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can the report's Inspect card be about a nameplate? | both | NO: it picks managed frames only, a HUD row | UI/Why.lua EntryUnderCursor, code |
| Q2 | Does the target's plate stay out of a fight, with EllesmereUI's plates and the player's settings? | forever | YES, 10 s at full, twice | q1637 step 1, shots 120022, 120037 |
| Q3 | The same in a fight? | forever | YES, 10 s at full | q1637 step 3, shot 120137 |
| Q4 | Does EllesmereUI's target frame hide with nothing ticked on row:target, and stay on Always, in and out of a fight? | forever | YES out of one; in one it hides with nothing ticked. Always ticked before a fight: not seen in game (ticked in a fight, it counts from the end by design, Frames.lua GetCombatShownFrames) | q1637 steps 1, 3, code |
| Q5 | Is it our row holding the plate (row off: it hides)? | forever | YES by our own share (1.00 to 0.00). EllesmereUI's plate stayed drawn: the user's target name row was on, and Support/EllesmereUI.lua ignores bodyAlpha (a bug of its own, the other way round from B170) | q1637 step 2 |
| Q6 | A friendly player's plate, the game's friendly option off | both | held back by design (Respect Blizzard setting) | offline followgametruth, targetnote |

## Plan tree
Q2 and Q3 yes, Q4 yes -> a setting: the reply stands (row:target). Q2 or Q3 no -> our bug: the timeline says which part went (our share, EllesmereUI's part, the plate itself) and the why line which row. Q4 no on Always -> the frame's row or EllesmereUI's own fade: read Support/EllesmereUI.lua FadeWithRows against the timeline.
Not covered: the player's other addons (GlowingBars, VeritasUI, RareScanner), a raid, a gamepad.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q1637) | 2026-12-26 | /cine debug targetstays | Q2, Q3, Q4 but one part, Q5 | 3 FAIL: step 2 the names bug; step 3 two test faults (row ticked in the fight; the mob died 3 s in). Fixed in the test |
