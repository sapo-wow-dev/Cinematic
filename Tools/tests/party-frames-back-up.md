# Party frames come all the way back up: test ledger
Goal: raid-style party frames CineMode brings back are never left faint (B228, v2.1.75, 2026-12-27).
Code: Frames.lua (ApplyAlpha, ns.RestoreTileAlpha, the two own-alpha hooks), Visions/HealVisionFrames.lua (Scan)
Card: Tools/audits/2026-12-27-party-frame-last-fade-step.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a member's alpha read secret after our own plain write? | both | YES | forever q911d, retail q797c |
| Q2 | Was the last step to full skipped then, on real frames? | forever | YES: fade 1, last set 0.987 | q911d's log |
| Q3 | Does writing the kept secret alpha (or SetAlphaFromBoolean's three) back work, no error or blocked line, out of a fight? | retail | YES, 30 of 30 | q9133 |
| Q4 | The same as a fight starts, fade 0.1 s (the player's)? | retail | YES, 5 of 5 at the start and later in it | q9133 |
| Q5 | Seen on screen: every frame full after fades of 0, 0.1 and 0.2 s? | retail | YES | q9133's shots |

## Plan tree
Q3 no (refused): write plain 1 in its place, then run the game's own range update; needs nothing more known.
Q3 yes, Q4 no: the fight's write is refused only there: the same fallback in fights.

## Offline
raidtilebackup.lua: 192 cells a client pass, 132 FAIL with the old behavior. partybackupkit.lua: step 10 whole, 8 PASS; old, 8 FAIL.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q9133 | 2026-12-27 | partyflicker backup, retail 12.1.7, follower dungeon | Q3, Q4, Q5: 8 PASS, 0 errors, 0 blocked | Forever not run (no second player); BetterBlizzFrames not loaded, so SetAlphaFromBoolean's three put back is proven offline only |
